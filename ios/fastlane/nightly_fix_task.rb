# frozen_string_literal: true

require "json"
require "open3"
require "timeout"

# Creates or updates the durable backlog task for a nightly test failure, pushes it to main, and starts
# a plan-only Orca workspace. The task lives in main's backlog; until KEEP-141 the nightly builds `skip`, so
# the fix is done there (label `skip-branch`, workspace from origin/skip). Plain Ruby with an injected command runner, so the failure paths can be
# tested without touching the real backlog or Orca. The Fastfile wires it to `nightly_beta` (ADR 0055).
module NightlyFixTask
  Result = Struct.new(
    :task_id, :branch, :workspace_started, :task_pushed, :updated_existing, :failed_step, :reason,
    keyword_init: true
  ) do
    def failed? = !failed_step.nil?

    def status_suffix
      if failed?
        suffix = "fix task: #{failed_step} failed"
        suffix += " (#{task_id} is on main; start it by hand)" if task_id && task_pushed && !workspace_started
        suffix += " (#{task_id} workspace started)" if task_id && workspace_started
        suffix += ": #{reason.to_s.lines.first.to_s.strip}" unless reason.to_s.empty?
        suffix
      elsif updated_existing
        "fix task #{task_id} updated"
      else
        "fix task #{task_id} started"
      end
    end
  end

  class Failure < StandardError
    attr_reader :step

    def initialize(step, reason)
      @step = step
      super(reason)
    end
  end

  def self.create(repo:, stage:, failures:, stage_errors: {}, base_tag:, tested_sha:, log_path:, runner: nil, log: nil, now: Time.now)
    runner ||= lambda do |args, chdir: nil, timeout: nil|
      if timeout
        Timeout.timeout(timeout) { Open3.capture3(*args, chdir: chdir) }
      else
        Open3.capture3(*args, chdir: chdir)
      end
    end
    log ||= ->(_message) {}
    task_id = nil
    branch = nil
    workspace_started = false
    task_pushed = false
    backlog_mutated = false
    updated_existing = false
    current_step = "collect failures"

    begin
      failures = failures.transform_values { |lines| lines.map(&:to_s).reject(&:empty?) }
      stage_errors = stage_errors.transform_values { |message| message.to_s.lines.first.to_s.strip }.reject { |_stage, message| message.empty? }
      if failures.values.all?(&:empty?)
        failures = stage_errors.empty? ? { stage => ["#{stage} failed (no test-result details were available)"] } : stage_errors.transform_values { |message| [message] }
      end
      failing_lines = failures.values.flatten
      keys = failing_lines.map { |line| test_key(line) }.reject(&:empty?).uniq
      log.call("collecting #{failing_lines.length} failure(s) from #{stage}")

      current_step = "git fetch"
      log.call("git fetch")
      command!(runner, ["git", "fetch", "origin", "--tags", "--prune", "--quiet"], step: current_step, chdir: repo)
      current_step = "git checkout origin/main"
      log.call("git checkout origin/main")
      command!(runner, ["git", "checkout", "--detach", "--quiet", "origin/main"], step: current_step, chdir: repo)

      current_step = "backlog task list"
      log.call("looking for an open nightly-fix task")
      list_output = command!(
        runner,
        ["backlog", "task", "list", "--status", "To Do,In Progress", "--labels", "nightly-fix", "--json"],
        step: current_step,
        chdir: repo
      )
      tasks = JSON.parse(list_output).fetch("tasks", [])
      existing = nil
      tasks.each do |task|
        current_step = "backlog task view #{task['id']}"
        view = command!(runner, ["backlog", "task", "view", task["id"], "--plain"], step: current_step, chdir: repo)
        if keys.any? { |key| view.include?(key) }
          existing = task
          break
        end
      end

      if existing
        task_id = existing.fetch("id")
        updated_existing = true
        current_step = "backlog task update"
        backlog_mutated = true
        log.call("updating #{task_id}")
        command!(
          runner,
          ["backlog", "task", "edit", task_id, "--append-notes", recurrence_note(stage, failures, stage_errors, base_tag, tested_sha, log_path, now)],
          step: current_step,
          chdir: repo
        )
      else
        current_step = "backlog task create"
        backlog_mutated = true
        log.call("creating a task")
        title = task_title(stage, failing_lines)
        description = task_description(stage, failures, stage_errors, base_tag, tested_sha, log_path)
        args = [
          "backlog", "task", "create", title,
          "--description", description,
          "--status", "To Do",
          "--labels", "skip-branch,nightly-fix,tech",
          "--priority", "High",
          "--type", "bug",
          "--project", "ios",
          "--milestone", "m-8",
          "--plain"
        ]
        failing_lines.each { |line| args.concat(["--ac", "Fix the cause so this passes: #{line}"]) }
        output = command!(runner, args, step: current_step, chdir: repo)
        match = output.match(/\bKEEP-(\d+)\b/i)
        raise Failure.new("parse backlog task", "backlog task create didn't print a KEEP-<n> id") unless match

        task_id = "KEEP-#{match[1]}"
      end

      current_step = "git add backlog"
      log.call("committing #{task_id}")
      command!(runner, ["git", "add", "--", "backlog/"], step: current_step, chdir: repo)
      current_step = "git diff backlog"
      _out, _err, status = run_command(runner, ["git", "diff", "--cached", "--quiet"], chdir: repo)
      if status.success?
        raise Failure.new(current_step, "no backlog changes to commit")
      elsif status.exitstatus != 1
        raise Failure.new(current_step, "git diff --cached --quiet failed")
      end
      current_step = "git commit backlog"
      action = updated_existing ? "Update" : "Create"
      command!(
        runner,
        ["git", "commit", "-m", "#{action} task: nightly #{stage.downcase} failures (#{task_id}) [ci skip]", "--", "backlog/"],
        step: current_step,
        chdir: repo
      )
      current_step = "git push main"
      log.call("pushing #{task_id} to main")
      _out, _err, push_status = run_command(runner, ["git", "push", "origin", "HEAD:main"], chdir: repo)
      unless push_status.success?
        log.call("push failed; fetching and rebasing onto origin/main before one retry")
        command!(runner, ["git", "fetch", "origin", "main"], step: "git fetch main", chdir: repo)
        begin
          command!(runner, ["git", "rebase", "origin/main"], step: "git rebase origin/main", chdir: repo)
        rescue Failure
          abort_rebase(runner, repo, log)
          raise
        end
        command!(runner, ["git", "push", "origin", "HEAD:main"], step: current_step, chdir: repo)
      end

      task_pushed = true
      return Result.new(task_id: task_id, task_pushed: true, updated_existing: true) if updated_existing

      current_step = "orca status"
      log.call("checking Orca")
      status_output = command!(runner, ["orca", "status", "--json"], step: current_step, chdir: repo)
      unless orca_ready?(status_output)
        current_step = "orca open"
        log.call("starting Orca")
        command!(runner, ["orca", "open"], step: current_step, chdir: repo, timeout: 120)
        current_step = "orca status"
        status_output = command!(runner, ["orca", "status", "--json"], step: current_step, chdir: repo)
        raise Failure.new(current_step, "Orca runtime is still unreachable") unless orca_ready?(status_output)
      end

      current_step = "main checkout"
      common_dir = command!(
        runner,
        ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
        step: current_step,
        chdir: repo
      ).strip
      main_repo = File.expand_path("..", common_dir)
      branch = "#{task_id}-Nightly-#{stage.include?('UI') && stage.include?('unit') ? 'Test' : (stage.include?('UI') ? 'UI' : 'Unit')}-Fix"
      prompt = "Work on #{task_id} with the backlog-task skill: start it, research the nightly failures, " \
               "record the plan in the task and ask me to approve it before implementing. " \
               "This is a skip task: the branch starts from origin/skip, and its PR takes `--base skip`. " \
               "`skip` doesn't have the task file yet: first take it from main " \
               "(`git checkout origin/main -- 'backlog/tasks/#{task_id.downcase} - *.md'`) and commit it with the start. " \
               "Don't change code before I approve."
      current_step = "orca worktree create"
      log.call("starting #{task_id} in #{branch}")
      create_output = command!(
        runner,
        [
          "orca", "worktree", "create",
          "--repo", "path:#{main_repo}",
          "--name", branch,
          "--branch", branch,
          "--base-branch", "origin/skip",
          "--agent", "claude",
          "--no-parent",
          "--comment", task_id,
          "--prompt", prompt,
          "--json"
        ],
        step: current_step,
        chdir: repo
      )
      begin
        created = JSON.parse(create_output)
        launch_kind = created.dig("result", "launch", "outcome", "kind") || created.dig("launch", "outcome", "kind")
        if created["ok"] == false || launch_kind.to_s.match?(/fail|error/i)
          raise Failure.new(current_step, "Orca created no agent launch: #{create_output.lines.first.to_s.strip}")
        end
      rescue JSON::ParserError
        # Older Orca versions may not return JSON despite --json; a zero exit status is the fallback.
      end
      workspace_started = true
      current_step = "orca display name"
      command!(
        runner,
        ["orca", "worktree", "set", "--worktree", "branch:#{branch}", "--display-name", "#{task_id} #{title}"],
        step: current_step,
        chdir: repo
      )
      Result.new(task_id: task_id, branch: branch, workspace_started: true, task_pushed: true)
    rescue Failure => e
      cleanup_unpushed_backlog(runner, repo, log) if backlog_mutated && !task_pushed
      Result.new(
        task_id: task_id,
        branch: branch,
        workspace_started: workspace_started,
        task_pushed: task_pushed,
        updated_existing: updated_existing,
        failed_step: e.step,
        reason: e.message
      )
    rescue StandardError => e
      cleanup_unpushed_backlog(runner, repo, log) if backlog_mutated && !task_pushed
      Result.new(
        task_id: task_id,
        branch: branch,
        workspace_started: workspace_started,
        task_pushed: task_pushed,
        updated_existing: updated_existing,
        failed_step: current_step,
        reason: "#{e.class}: #{e.message}"
      )
    end
  end

  def self.test_key(line)
    key = line.to_s.split(/:\s+/, 2).first.to_s.strip
    key.empty? ? line.to_s.strip : key
  end
  private_class_method :test_key

  def self.task_title(stage, lines)
    first = test_key(lines.first)
    first = first[0, 80] + "…" if first.length > 80
    label = stage.downcase.sub(/\s+tests\z/, "")
    "Nightly: fix failing #{label} tests (#{lines.length}): #{first}"
  end
  private_class_method :task_title

  def self.task_description(stage, failures, stage_errors, base_tag, tested_sha, log_path)
    range = base_tag.to_s.empty? ? "unknown" : "#{base_tag}..#{tested_sha}"
    sections = failures.map do |failed_stage, lines|
      "#{failed_stage}:\n#{lines.map { |line| "- #{line}" }.join("\n")}"
    end
    error_sections = stage_error_sections(failures, stage_errors)
    <<~MD
      The nightly failed on `skip`. Research the failures and write a plan in this task; wait for the user's approval before changing code.

      - Stage: #{stage}
      - Tested commit: `#{tested_sha}`
      - Commit range: `#{range}`
      - Nightly log: `#{log_path.empty? ? 'not set (run through nightly_beta.sh)' : log_path}`
      - Unit results: `ios/fastlane/test_output/unit/`
      - Unit log: `ios/fastlane/test_output/logs/unit-tests.log`
      - UI results and per-test app logs: `ios/fastlane/test_output/ui/`

      ## Failing tests

      #{sections.join("\n\n")}
      #{error_sections}
    MD
  end
  private_class_method :task_description

  def self.recurrence_note(stage, failures, stage_errors, base_tag, tested_sha, log_path, now)
    range = base_tag.to_s.empty? ? "unknown" : "#{base_tag}..#{tested_sha}"
    lines = failures.values.flatten.map { |line| "- #{line}" }.join("\n")
    error_sections = stage_error_sections(failures, stage_errors)
    <<~MD
      ### Nightly recurrence #{now.utc.strftime('%Y-%m-%d %H:%M UTC')}

      - Stage: #{stage}
      - Tested commit: `#{tested_sha}`
      - Commit range: `#{range}`
      - Nightly log: `#{log_path.empty? ? 'not set (run through nightly_beta.sh)' : log_path}`
      - Results: `ios/fastlane/test_output/unit/` and `ios/fastlane/test_output/ui/`

      #{lines}
      #{error_sections}
    MD
  end
  private_class_method :recurrence_note

  def self.stage_error_sections(failures, stage_errors)
    sections = stage_errors.reject { |failed_stage, message| Array(failures[failed_stage]).include?(message) }
                       .map { |failed_stage, message| "- #{failed_stage}: #{message}" }
    sections.empty? ? "" : "## Stage errors\n\n#{sections.join("\n")}"
  end
  private_class_method :stage_error_sections

  def self.orca_ready?(output)
    data = JSON.parse(output)
    data["ok"] == true && data.dig("result", "app", "running") == true && data.dig("result", "runtime", "reachable") == true
  rescue JSON::ParserError
    false
  end
  private_class_method :orca_ready?

  def self.abort_rebase(runner, repo, log)
    _out, err, status = run_command(runner, ["git", "rebase", "--abort"], chdir: repo)
    log.call("aborted the conflicted rebase") if status.success?
    log.call("warning: couldn't abort the conflicted rebase: #{err.to_s.strip}") unless status.success?
  rescue StandardError => e
    log.call("warning: couldn't abort the conflicted rebase: #{e.message}")
  end
  private_class_method :abort_rebase

  # The nightly worktree was clean before this module ran. Drop uncommitted backlog edits so a failed
  # create/commit can't block the next night; a local commit stays for the next checkout to discard.
  def self.cleanup_unpushed_backlog(runner, repo, log)
    log.call("cleaning unpushed backlog changes")
    [["git", "reset", "--hard", "HEAD"], ["git", "clean", "-fd", "--", "backlog/"]].each do |args|
      _out, err, status = run_command(runner, args, chdir: repo)
      log.call("warning: #{args.join(' ')} failed: #{err.to_s.strip}") unless status.success?
    rescue StandardError => e
      log.call("warning: #{args.join(' ')} failed: #{e.message}")
    end
  end
  private_class_method :cleanup_unpushed_backlog

  def self.run_command(runner, args, chdir:)
    runner.call(args, chdir: chdir)
  end
  private_class_method :run_command

  def self.command!(runner, args, step:, chdir:, timeout: nil)
    out, err, status = runner.call(args, chdir: chdir, timeout: timeout)
    return out if status.success?

    detail = [err, out].map { |value| value.to_s.strip }.reject(&:empty?).first.to_s
    detail = detail.lines.first.to_s.strip if detail
    raise Failure.new(step, "#{args.first} failed#{detail.empty? ? '' : ": #{detail}"}")
  rescue Errno::ENOENT => e
    raise Failure.new(step, "#{args.first} is not available: #{e.message}")
  rescue Timeout::Error
    raise Failure.new(step, "#{args.first} timed out after #{timeout} seconds")
  end
  private_class_method :command!
end

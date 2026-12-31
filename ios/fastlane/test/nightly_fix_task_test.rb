# frozen_string_literal: true

# Tests of fastlane/nightly_fix_task.rb with a fake command runner.
# Run from ios/: ruby fastlane/test/nightly_fix_task_test.rb

require "minitest/autorun"
require_relative "../nightly_fix_task"

FakeStatus = Struct.new(:exitstatus) do
  def success? = exitstatus.zero?
end

def ok(output = "")
  [output, "", FakeStatus.new(0)]
end

def command_failure(output = "", error = "failed")
  [output, error, FakeStatus.new(1)]
end

class FakeRunner
  attr_reader :calls

  def initialize
    @calls = []
    @routes = []
  end

  def on(prefix, *responses, &block)
    responses = [["", "", FakeStatus.new(0)]] if responses.empty? && !block
    @routes.unshift([prefix, responses, block])
  end

  def call(args, chdir:, timeout: nil)
    @calls << { args: args, chdir: chdir, timeout: timeout }
    route = @routes.find { |prefix, _responses, _block| args[0, prefix.length] == prefix }
    raise "unexpected command: #{args.inspect}" unless route

    _prefix, responses, block = route
    return block.call(args) if block

    raise "no response left for #{args.inspect}" if responses.empty? && !block

    response = responses.length > 1 ? responses.shift : responses.first
    raise response if response.is_a?(Exception)

    response
  end

  def commands(*prefix)
    @calls.select { |call| call[:args][0, prefix.length] == prefix }.map { |call| call[:args] }
  end
end

class NightlyFixTaskTest < Minitest::Test
  REPO = "/tmp/keep-nightly"
  SHA = "a" * 40
  BASE_TAG = "nightly/keep-0.9-2"
  LOG = "/Users/test/Library/Logs/KeepNightly/2026-12-11-0100.log"
  UI_FAILURE = "KeepUITests/AccountsUITests/testEditAccount(): Timed out while evaluating UI query"
  UNIT_FAILURE = "AccountsTests/AccountsViewModelTests/testLoad(): expected true"

  def setup
    @runner = FakeRunner.new
    @logs = []
    @runner.on(["git", "fetch"], ok)
    # Like git, leaves a folder behind, so the module has something to remove.
    @runner.on(["git", "worktree", "add"]) { |args| Dir.mkdir(args[-2]) && ok }
    @runner.on(["git", "worktree", "remove"], ok)
    @runner.on(["git", "add"], ok)
    @runner.on(["git", "diff", "--cached", "--quiet"], command_failure)
    @runner.on(["git", "commit"], ok)
    @runner.on(["git", "push"], ok)
    @runner.on(["git", "rev-parse"], ok("/Users/test/Developer/ExpenseTracker/.git\n"))
    @runner.on(["backlog", "task", "list"], ok(JSON.generate("tasks" => [])))
    @runner.on(["backlog", "task", "create"], ok("Created task KEEP-172\n"))
    @runner.on(["orca", "status"], ok(JSON.generate(
      "ok" => true,
      "result" => {
        "app" => { "running" => true },
        "runtime" => { "reachable" => true }
      }
    )))
    @runner.on(["orca", "worktree", "create"], ok("{}"))
    @runner.on(["orca", "worktree", "set"], ok)
  end

  def create(stage: "UI tests", failures: { stage => [UI_FAILURE] }, **options)
    NightlyFixTask.create(
      repo: REPO,
      stage: stage,
      failures: failures,
      base_tag: BASE_TAG,
      tested_sha: SHA,
      log_path: LOG,
      runner: @runner,
      log: ->(message) { @logs << message },
      **options
    )
  end

  def test_creates_a_task_with_failures_paths_range_and_a_plan_only_prompt
    result = create
    refute result.failed?, result.reason
    assert_equal "KEEP-172", result.task_id
    assert result.workspace_started
    assert result.task_pushed

    create_command = @runner.commands("backlog", "task", "create").fetch(0)
    description = create_command[create_command.index("--description") + 1]
    assert_includes description, UI_FAILURE
    assert_includes description, LOG
    assert_includes description, "ios/fastlane/test_output/ui/"
    assert_includes description, "ios/fastlane/test_output/unit/"
    assert_includes description, "#{BASE_TAG}..#{SHA}"
    assert_includes description, SHA
    assert_includes create_command, "skip-branch,nightly-fix,tech"
    assert_equal "m-8", create_command[create_command.index("--milestone") + 1]
    assert_includes description, "The nightly failed on `skip`."
    refute_includes create_command.join(" "), "tests tests"

    workspace_command = @runner.commands("orca", "worktree", "create").fetch(0)
    prompt = workspace_command[workspace_command.index("--prompt") + 1]
    assert_match(/plan/, prompt)
    assert_match(/approve/, prompt)
    assert_includes workspace_command, "KEEP-172-Nightly-UI-Fix"
    assert_equal "origin/skip", workspace_command[workspace_command.index("--base-branch") + 1]
    assert_includes prompt, "git checkout origin/main -- 'backlog/tasks/keep-172 - *.md'"
    assert_includes prompt, "--base skip"
    # The task itself still lands in main's backlog.
    assert_equal [["git", "push", "origin", "HEAD:main"]], @runner.commands("git", "push")
  end

  def test_stage_error_is_kept_alongside_bundle_failures
    result = create(stage_errors: { "UI tests" => "simulator boot failed" })
    refute result.failed?, result.reason
    description = @runner.commands("backlog", "task", "create").fetch(0).join(" ")
    assert_includes description, UI_FAILURE
    assert_includes description, "Stage errors"
    assert_includes description, "simulator boot failed"
  end

  def test_stage_error_is_used_when_no_bundle_was_produced
    result = create(failures: { "UI tests" => [] }, stage_errors: { "UI tests" => "simulator boot failed" })
    refute result.failed?, result.reason
    description = @runner.commands("backlog", "task", "create").fetch(0).join(" ")
    assert_includes description, "simulator boot failed"
  end

  def test_unit_failures_also_create_a_fix_task
    result = create(stage: "unit tests", failures: { "unit tests" => [UNIT_FAILURE] })
    refute result.failed?, result.reason
    assert_equal "KEEP-172", result.task_id
    assert_includes @runner.commands("orca", "worktree", "create").fetch(0), "KEEP-172-Nightly-Unit-Fix"
  end

  def test_both_stages_share_one_task_and_workspace
    result = create(
      stage: "unit tests and UI tests",
      failures: { "unit tests" => [UNIT_FAILURE], "UI tests" => [UI_FAILURE] }
    )
    refute result.failed?, result.reason
    assert_equal 1, @runner.commands("backlog", "task", "create").length
    assert_includes @runner.commands("orca", "worktree", "create").fetch(0), "KEEP-172-Nightly-Test-Fix"
  end

  def test_same_open_test_updates_the_existing_task_without_another_workspace
    @runner.on(["backlog", "task", "list"], ok(JSON.generate("tasks" => [{ "id" => "KEEP-170" }])))
    @runner.on(["backlog", "task", "view"], ok("Existing nightly task\n#{UI_FAILURE}\n"))
    @runner.on(["backlog", "task", "edit"], ok)

    result = create
    refute result.failed?, result.reason
    assert_equal "KEEP-170", result.task_id
    assert result.updated_existing
    refute result.workspace_started
    assert_empty @runner.commands("backlog", "task", "create")
    assert_empty @runner.commands("orca", "worktree", "create")
    note = @runner.commands("backlog", "task", "edit").fetch(0).join(" ")
    assert_includes note, UI_FAILURE
    assert_includes note, "#{BASE_TAG}..#{SHA}"
  end

  def test_new_tests_create_a_new_task_instead_of_updating_an_unrelated_one
    @runner.on(["backlog", "task", "list"], ok(JSON.generate("tasks" => [{ "id" => "KEEP-170" }])))
    @runner.on(["backlog", "task", "view"], ok("Existing nightly task for a different test"))

    result = create
    refute result.failed?, result.reason
    assert_equal "KEEP-172", result.task_id
    refute result.updated_existing
    assert_equal 1, @runner.commands("backlog", "task", "create").length
  end

  def test_missing_backlog_names_the_step_and_does_not_raise
    @runner.on(["backlog", "task", "list"], Errno::ENOENT.new("backlog"))
    result = create
    assert result.failed?
    assert_equal "backlog task list", result.failed_step
    assert_includes result.status_suffix, "backlog task list failed"
    assert_includes result.reason, "is not available"
  end

  def test_missing_orca_names_the_step_after_the_task_reaches_main
    @runner.on(["orca", "status"], Errno::ENOENT.new("orca"))
    result = create
    assert result.failed?
    assert_equal "orca status", result.failed_step
    assert_includes result.reason, "is not available"
    assert result.task_pushed
    refute result.workspace_started
    assert_includes result.status_suffix, "KEEP-172 is on main; start it by hand"
  end

  def test_orca_open_failure_names_the_step
    @runner.on(["orca", "status"], ok(JSON.generate("ok" => false, "result" => {})), ok(JSON.generate("ok" => false, "result" => {})))
    @runner.on(["orca", "open"], command_failure("", "could not launch"))
    result = create
    assert result.failed?
    assert_equal "orca open", result.failed_step
    assert_includes result.status_suffix, "orca open failed"
  end

  def test_orca_open_success_is_retried_and_timed
    @runner.on(
      ["orca", "status"],
      ok(JSON.generate("ok" => false, "result" => {})),
      ok(JSON.generate("ok" => true, "result" => { "app" => { "running" => true }, "runtime" => { "reachable" => true } }))
    )
    @runner.on(["orca", "open"], ok)
    result = create
    refute result.failed?, result.reason
    open_call = @runner.calls.find { |call| call[:args] == ["orca", "open"] }
    assert_equal 120, open_call[:timeout]
  end

  def test_worktree_create_failure_names_the_step
    @runner.on(["orca", "worktree", "create"], command_failure("", "create failed"))
    result = create
    assert result.failed?
    assert_equal "orca worktree create", result.failed_step
    assert result.task_pushed
    assert_includes result.status_suffix, "KEEP-172 is on main; start it by hand"
  end

  def test_worktree_created_without_an_agent_launch_is_a_failure
    @runner.on(
      ["orca", "worktree", "create"],
      ok(JSON.generate("ok" => true, "result" => { "launch" => { "outcome" => { "kind" => "failed" } } }))
    )
    result = create
    assert result.failed?
    assert_equal "orca worktree create", result.failed_step
    refute result.workspace_started
    assert_includes result.status_suffix, "created no agent launch"
  end

  def test_push_rejected_once_rebases_and_retries
    @runner.on(["git", "push"], command_failure("", "rejected"), ok)
    @runner.on(["git", "rebase"], ok)
    result = create
    refute result.failed?, result.reason
    assert_equal 2, @runner.commands("git", "push").length
    assert_equal 1, @runner.commands("git", "rebase").length
  end

  def test_push_rejected_twice_names_the_step_and_keeps_the_task_local
    @runner.on(["git", "push"], command_failure("", "rejected"), command_failure("", "rejected again"))
    @runner.on(["git", "rebase"], ok)
    result = create
    assert result.failed?
    assert_equal "git push main", result.failed_step
    refute result.task_pushed
    assert_includes result.status_suffix, "git push main failed"
    refute_includes result.status_suffix, "is on main"
  end

  def test_no_backlog_changes_names_the_commit_step
    @runner.on(["git", "diff", "--cached", "--quiet"], ok)
    result = create
    assert result.failed?
    assert_equal "git diff backlog", result.failed_step
    assert_includes result.status_suffix, "no backlog changes to commit"
  end

  def backlog_dir
    @runner.commands("git", "worktree", "add").fetch(0)[-2]
  end

  def assert_checkout_untouched
    %w[checkout reset clean switch].each { |verb| assert_empty @runner.commands("git", verb) }
    assert_equal [["git", "worktree", "remove", "--force", backlog_dir]], @runner.commands("git", "worktree", "remove")
    refute_path_exists File.dirname(backlog_dir)
  end

  def test_the_task_is_written_in_a_temporary_worktree_of_main
    result = create
    refute result.failed?, result.reason
    assert_equal "origin/main", @runner.commands("git", "worktree", "add").fetch(0).last
    refute_equal REPO, backlog_dir
    writes = @runner.calls.select do |call|
      call[:args][0] == "backlog" || %w[add diff commit push rebase].include?(call[:args][1])
    end
    refute_empty writes
    assert_equal [backlog_dir], writes.map { |call| call[:chdir] }.uniq
    assert_checkout_untouched
  end

  def test_conflicted_rebase_drops_the_temporary_worktree
    @runner.on(["git", "push"], command_failure("", "rejected"))
    @runner.on(["git", "rebase"], command_failure("", "conflict"))
    result = create
    assert result.failed?
    assert_equal "git rebase origin/main", result.failed_step, @runner.calls.inspect
    refute result.task_pushed
    assert_checkout_untouched
  end

  def test_failed_commit_drops_the_temporary_worktree
    @runner.on(["git", "commit"], command_failure("", "commit failed"))
    result = create
    assert result.failed?
    assert_equal "git commit backlog", result.failed_step
    assert_checkout_untouched
  end

  def test_worktree_add_failure_names_the_step_and_touches_nothing
    @runner.on(["git", "worktree", "add"], command_failure("", "no origin/main"))
    result = create
    assert result.failed?
    assert_equal "git worktree add origin/main", result.failed_step
    assert_empty @runner.commands("backlog")
    assert_empty @runner.commands("git", "worktree", "remove")
    refute_path_exists File.dirname(backlog_dir)
  end

  def test_a_failed_worktree_removal_is_only_a_warning
    @runner.on(["git", "worktree", "remove"], command_failure("", "locked"))
    result = create
    refute result.failed?, result.reason
    assert_includes @logs.join("\n"), "couldn't remove the temporary worktree: locked"
  end
end

# frozen_string_literal: true

# Tests of the launchd wrapper's power parsing and the installer's plist freshness check.
# Run from ios/: ruby fastlane/test/nightly_scripts_test.rb

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "shellwords"
require "tmpdir"

class NightlyScriptsTest < Minitest::Test
  NIGHTLY_DIR = File.expand_path("../../scripts/nightly", __dir__)
  POWER_SCRIPT = File.join(NIGHTLY_DIR, "nightly_power.sh")
  INSTALLER = File.join(NIGHTLY_DIR, "install_nightly.sh")
  TEMPLATE = File.join(NIGHTLY_DIR, "com.vpogorelskiy.keep.nightly.plist.template")

  def power_source(output)
    Dir.mktmpdir("keep-power") do |dir|
      pmset = File.join(dir, "pmset")
      File.write(pmset, "#!/bin/zsh\nprintf '%s' #{Shellwords.escape(output)}\n")
      FileUtils.chmod(0o755, pmset)
      out, _err, status = Open3.capture3(
        { "PATH" => "#{dir}:#{ENV.fetch('PATH')}" },
        "zsh", "-c", 'source "$1"; nightly_power_source', "_", POWER_SCRIPT
      )
      [out, status]
    end
  end

  def test_ac_power_is_recognized
    out, status = power_source("Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t80%; AC attached; not charging present: true\n")
    assert status.success?, status.inspect
    assert_equal "ac\n", out
  end

  def test_battery_power_is_recognized
    out, status = power_source("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t42%; discharging; 3:05 remaining\n")
    assert status.success?, status.inspect
    assert_equal "battery\n", out
  end

  def test_unknown_power_output_fails
    _out, status = power_source("pmset: something unexpected\n")
    refute status.success?
    assert_equal 2, status.exitstatus
  end

  def with_installer_fixture
    Dir.mktmpdir("keep-installer") do |root|
      home = File.join(root, "home")
      scripts = File.join(root, "repo", "ios", "scripts", "nightly")
      launch_agents = File.join(home, "Library", "LaunchAgents")
      FileUtils.mkdir_p([scripts, launch_agents])
      FileUtils.cp(INSTALLER, scripts)
      FileUtils.cp(TEMPLATE, scripts)
      nightly_path = File.join(root, "keep-nightly")
      plist = File.join(launch_agents, "com.vpogorelskiy.keep.nightly.plist")
      rendered = File.read(TEMPLATE)
                      .gsub("__REPO__", nightly_path)
                      .gsub("__HOME__", home)
                      .gsub("__HOUR__", "1")
                      .gsub("__MINUTE__", "0")
      File.write(plist, rendered)
      yield home, File.join(scripts, File.basename(INSTALLER)), nightly_path, plist
    end
  end

  def installer_check(home, installer, nightly_path)
    Open3.capture3({ "HOME" => home }, "zsh", installer, "--check", "--path", nightly_path)
  end

  def test_check_passes_for_the_rendered_template
    with_installer_fixture do |home, installer, nightly_path, _plist|
      out, err, status = installer_check(home, installer, nightly_path)
      assert status.success?, "#{out}\n#{err}"
      assert_match(/up to date/, out)
    end
  end

  def test_check_fails_for_the_old_wage_agent
    with_installer_fixture do |home, installer, nightly_path, plist|
      stale = File.read(plist)
                 .gsub("KEEP_NIGHTLY_REPO", "WAGE_NIGHTLY_REPO")
                 .gsub(nightly_path, File.join(File.dirname(home), "wage-nightly"))
      File.write(plist, stale)
      out, err, status = installer_check(home, installer, nightly_path)
      refute status.success?
      assert_match(/stale/, err)
    end
  end

  def test_wrapper_defaults_to_its_own_worktree_and_finishes_a_dry_run
    with_wrapper_fixture(bundle_body: <<~SH) do |home, scripts, env|
      if [[ "$1" == exec ]]; then
        printf '%s\\n' 'Dry run: 1 app commit(s)' >"$ET_NIGHTLY_STATUS_FILE"
      fi
      exit 0
    SH
      out, err, status = Open3.capture3(env, "zsh", File.join(scripts, "nightly_beta.sh"), "--dry-run")
      assert status.success?, "#{out}\n#{err}"
      last_run = JSON.parse(File.read(File.join(home, "Library", "Logs", "KeepNightly", "last-run.json")))
      assert_equal "dry_run", last_run.fetch("result")
      assert_includes last_run.fetch("log"), "KeepNightly"
    end
  end

  def test_wrapper_checks_out_skip_by_default
    with_wrapper_fixture(bundle_body: "exit 0\n") do |home, scripts, env|
      out, err, status = Open3.capture3(env, "zsh", File.join(scripts, "nightly_beta.sh"), "--dry-run")
      assert status.success?, "#{out}\n#{err}"
      assert_includes File.read(File.join(home, "git-calls")).lines(chomp: true), "checkout --detach --quiet origin/skip"
    end
  end

  def test_started_fix_task_is_the_only_report
    with_wrapper_fixture(bundle_body: <<~SH) do |home, scripts, env|
      if [[ "$1" == exec ]]; then
        printf '%s\\n' 'UI tests failed (fix task KEEP-172 started)' >"$ET_NIGHTLY_STATUS_FILE"
        exit 1
      fi
      exit 0
    SH
      _out, _err, status = Open3.capture3(env, "zsh", File.join(scripts, "nightly_beta.sh"), "--dry-run")
      refute status.success?
      last_run_path = File.join(home, "Library", "Logs", "KeepNightly", "last-run.json")
      assert File.exist?(last_run_path), Dir.glob(File.join(home, "Library", "Logs", "KeepNightly", "*.log")).map { |path| File.read(path) }.join("\n")
      last_run = JSON.parse(File.read(last_run_path))
      assert_equal "failed", last_run.fetch("result")
      assert_equal "KEEP-172", last_run.fetch("fix_task")
      refute File.exist?(File.join(home, "notification-posted"))
    end
  end

  def test_fix_task_failure_still_posts_a_notification
    with_wrapper_fixture(bundle_body: <<~SH) do |home, scripts, env|
      if [[ "$1" == exec ]]; then
        printf '%s\\n' 'UI tests failed (fix task: orca status failed: unavailable)' >"$ET_NIGHTLY_STATUS_FILE"
        exit 1
      fi
      exit 0
    SH
      _out, _err, status = Open3.capture3(env, "zsh", File.join(scripts, "nightly_beta.sh"), "--dry-run")
      refute status.success?
      assert File.exist?(File.join(home, "notification-posted"))
    end
  end

  def with_wrapper_fixture(bundle_body:)
    Dir.mktmpdir("keep-wrapper") do |root|
      home = File.join(root, "home")
      repo = File.join(root, "repo")
      scripts = File.join(repo, "ios", "scripts", "nightly")
      shims = File.join(home, ".rbenv", "shims")
      launch_agents = File.join(home, "Library", "LaunchAgents")
      FileUtils.mkdir_p([scripts, shims, launch_agents, File.join(repo, "ios")])
      %w[nightly_beta.sh nightly_power.sh install_nightly.sh com.vpogorelskiy.keep.nightly.plist.template].each do |name|
        FileUtils.cp(File.join(NIGHTLY_DIR, name), scripts)
      end
      write_executable(File.join(shims, "pmset"), "printf '%s\\n' \"Now drawing from 'AC Power'\"\n")
      write_executable(File.join(shims, "git"), <<~SH)
        print -r -- "$*" >>"$HOME/git-calls"
        case "$1" in
          status) exit 0 ;;
          log) printf '%s\\n' 'abc123 test commit' ;;
          *) exit 0 ;;
        esac
      SH
      write_executable(File.join(shims, "bundle"), bundle_body)
      write_executable(File.join(shims, "osascript"), "touch \"$HOME/notification-posted\"\n")
      plist = File.read(File.join(scripts, "com.vpogorelskiy.keep.nightly.plist.template"))
                  .gsub("__REPO__", repo)
                  .gsub("__HOME__", home)
                  .gsub("__HOUR__", "1")
                  .gsub("__MINUTE__", "0")
      File.write(File.join(launch_agents, "com.vpogorelskiy.keep.nightly.plist"), plist)
      env = { "HOME" => home, "KEEP_NIGHTLY_REPO" => nil, "KEEP_NIGHTLY_REF" => nil }
      yield home, scripts, env
    end
  end

  def write_executable(path, body)
    File.write(path, "#!/bin/zsh\n#{body}")
    FileUtils.chmod(0o755, path)
  end
end

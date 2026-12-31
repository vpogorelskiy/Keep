# frozen_string_literal: true

# Two nightly runs in a row over throwaway git repositories: the real wrapper and fix-task module, real git,
# stubbed bundle (fastlane), backlog and orca. Nothing outside the temp folder is read or written.
# Run from ios/: ruby fastlane/test/nightly_checkout_test.rb

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

class NightlyCheckoutTest < Minitest::Test
  NIGHTLY_DIR = File.expand_path("../../scripts/nightly", __dir__)
  MODULE_FILE = File.expand_path("../nightly_fix_task.rb", __dir__)
  MAIN_ICONS = "ios/Packages/Core/Icons/Sources/Icons/Resources/ColorfulIcons.xcassets/Colorful"
  SKIP_ICONS = "shared/Core/Icons/Sources/Icons/Resources/ColorfulIcons.xcassets/Colorful"
  ICON = "salad.imageset/salad.png"

  def setup
    @root = File.realpath(Dir.mktmpdir("keep-nightly-checkout"))
    @home = File.join(@root, "home")
    @origin = File.join(@root, "origin.git")
    @checkout = File.join(@root, "keep-nightly")
    @shims = File.join(@home, ".rbenv", "shims")
    FileUtils.mkdir_p([@shims, File.join(@home, "tmp")])
    write(File.join(@home, ".config", "keep", "icons", "ColorfulIcons.xcassets", "Colorful", ICON), "private icon")
    @env = {
      "HOME" => @home, "TMPDIR" => File.join(@home, "tmp"), "ZDOTDIR" => nil,
      "KEEP_NIGHTLY_REPO" => nil, "KEEP_NIGHTLY_REF" => nil,
      "GIT_CONFIG_NOSYSTEM" => "1", "GIT_AUTHOR_NAME" => "Test", "GIT_AUTHOR_EMAIL" => "test@example.com",
      "GIT_COMMITTER_NAME" => "Test", "GIT_COMMITTER_EMAIL" => "test@example.com"
    }
    create_repositories
    create_shims
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_the_run_after_failing_tests_builds_skip_again_and_the_task_is_on_main
    skip_sha = git("rev-parse", "HEAD")

    run_nightly(tests: "fail")
    assert_equal "KEEP-900", last_run.fetch("fix_task"), log
    assert_equal "UI tests failed (fix task KEEP-900 started)", last_run.fetch("summary"), log
    assert_checkout_clean_on(skip_sha)
    assert_equal "task\n", git_origin("show", "main:backlog/tasks/keep-900.md") + "\n"

    run_nightly(tests: "pass")
    assert_equal "uploaded", last_run.fetch("result"), log
    assert_equal [skip_sha, skip_sha], File.readlines(File.join(@home, "built"), chomp: true)
    assert_checkout_clean_on(skip_sha)
  end

  def test_a_fix_task_that_fails_halfway_leaves_the_checkout_clean
    skip_sha = git("rev-parse", "HEAD")

    run_nightly(tests: "fail", backlog: "fail")

    assert_includes last_run.fetch("summary"), "fix task: backlog task create failed", log
    assert_checkout_clean_on(skip_sha)
  end

  def test_a_rejected_push_leaves_the_checkout_clean
    skip_sha = git("rev-parse", "HEAD")
    hook = File.join(@origin, "hooks", "pre-receive")
    write(hook, "#!/bin/sh\nexit 1\n")
    FileUtils.chmod(0o755, hook)

    run_nightly(tests: "fail")

    assert_includes last_run.fetch("summary"), "fix task: git push main failed", log
    assert_checkout_clean_on(skip_sha)
  end

  def test_merged_icons_left_on_main_do_not_stop_the_run
    # As found on 2026-12-31: the checkout is moved back to skip with main's merged icons in it.
    write(File.join(@checkout, MAIN_ICONS, ICON), "private icon")
    assert_match(/salad/, git("status", "--porcelain", "--untracked-files=all"))

    run_nightly(tests: "pass")

    assert_equal "uploaded", last_run.fetch("result"), log
    refute_path_exists File.join(@checkout, MAIN_ICONS, ICON)
  end

  def test_merged_icons_unignored_by_the_runs_own_checkout_are_removed
    git("checkout", "--quiet", "--detach", "origin/main")
    write(File.join(@checkout, MAIN_ICONS, ICON), "private icon")

    run_nightly(tests: "pass")

    assert_equal "uploaded", last_run.fetch("result"), log
    assert_checkout_clean_on(git("rev-parse", "origin/skip"))
    refute_path_exists File.join(@checkout, MAIN_ICONS, ICON)
  end

  def test_a_file_that_differs_from_the_private_icon_is_kept_and_stops_the_run
    file = File.join(@checkout, MAIN_ICONS, ICON)
    write(file, "someone's own work")

    run_nightly(tests: "pass")

    assert_includes last_run.fetch("reason"), "local changes", log
    assert_equal "someone's own work", File.read(file)
    refute_path_exists File.join(@home, "built")
  end

  private

  def create_repositories
    seed = File.join(@root, "seed")
    sh("git", "init", "--quiet", "--bare", "--initial-branch=main", @origin)
    sh("git", "clone", "--quiet", @origin, seed)
    write(File.join(seed, "backlog", "config.yml"), "project_name: test\n")
    write(File.join(seed, "ios", "Gemfile"), "")
    write(File.join(seed, ".gitignore"), "#{MAIN_ICONS}/*.imageset\n")
    scripts = File.join(seed, "ios", "scripts", "nightly")
    FileUtils.mkdir_p(scripts)
    %w[nightly_beta.sh nightly_power.sh install_nightly.sh com.vpogorelskiy.keep.nightly.plist.template].each do |name|
      FileUtils.cp(File.join(NIGHTLY_DIR, name), scripts, preserve: true)
    end
    commit(seed, "main")
    sh("git", "-C", seed, "push", "--quiet", "origin", "HEAD:main")

    write(File.join(seed, ".gitignore"), "#{SKIP_ICONS}/*.imageset\n")
    commit(seed, "skip")
    sh("git", "-C", seed, "push", "--quiet", "origin", "HEAD:skip")

    sh("git", "clone", "--quiet", @origin, @checkout)
    git("checkout", "--quiet", "--detach", "origin/skip")
  end

  # `bundle exec fastlane` records the commit it was asked to build; with failing tests it runs the real
  # fix-task module, as the lane does. backlog and orca are called by absolute path, never from PATH: the
  # wrapper puts the real Orca first there.
  def create_shims
    driver = File.join(@root, "fix_task_driver.rb")
    write(driver, <<~RUBY)
      require #{MODULE_FILE.inspect}
      runner = lambda do |args, chdir: nil, timeout: nil|
        args = [File.join(#{@shims.inspect}, args[0]), *args.drop(1)] if %w[backlog orca].include?(args[0])
        Open3.capture3(*args, chdir: chdir)
      end
      fix = NightlyFixTask.create(
        repo: #{@checkout.inspect}, stage: "UI tests", failures: { "UI tests" => ["Suite/test(): failed"] },
        base_tag: "nightly/keep-1-1", tested_sha: "abc", log_path: "", runner: runner, log: ->(message) { puts message }
      )
      File.write(ENV.fetch("ET_NIGHTLY_STATUS_FILE"), "UI tests failed (\#{fix.status_suffix})")
    RUBY
    shim("bundle", <<~SH)
      [[ $1 == exec ]] || exit 0
      git rev-parse HEAD >>"$HOME/built"
      [[ -z $(git status --porcelain) ]] || exit 3
      if [[ $(<"$HOME/tests") == fail ]]; then
        #{RbConfig.ruby} #{driver}
        exit 1
      fi
      print 'Uploaded build 2' >"$ET_NIGHTLY_STATUS_FILE"
    SH
    shim("backlog", <<~SH)
      case "$2" in
        list) print '{"tasks":[]}' ;;
        create)
          mkdir -p backlog/tasks
          print task >backlog/tasks/keep-900.md
          [[ $(<"$HOME/backlog") == fail ]] && exit 1
          print 'Created task KEEP-900' ;;
      esac
    SH
    shim("orca", <<~SH)
      case "$1" in
        status) print '{"ok":true,"result":{"app":{"running":true},"runtime":{"reachable":true}}}' ;;
        *) print '{}' ;;
      esac
    SH
    shim("pmset", "print \"Now drawing from 'AC Power'\"\n")
    shim("osascript", "exit 0\n")
  end

  def run_nightly(tests:, backlog: "pass")
    write(File.join(@home, "tests"), tests)
    write(File.join(@home, "backlog"), backlog)
    # A dated log name has minute precision, so two runs append to the same file.
    Open3.capture3(@env, "zsh", File.join(@checkout, "ios", "scripts", "nightly", "nightly_beta.sh"), "--dry-run")
  end

  def last_run
    JSON.parse(File.read(File.join(@home, "Library", "Logs", "KeepNightly", "last-run.json")))
  end

  def log
    Dir.glob(File.join(@home, "Library", "Logs", "KeepNightly", "*.log")).map { |file| File.read(file) }.join("\n")
  end

  def assert_checkout_clean_on(sha)
    assert_equal sha, git("rev-parse", "HEAD"), log
    assert_empty git("status", "--porcelain"), log
    assert_equal 1, git("worktree", "list", "--porcelain").scan(/^worktree /).length, log
  end

  def git(*args)
    sh("git", "-C", @checkout, *args)
  end

  def git_origin(*args)
    sh("git", "-C", @origin, *args)
  end

  def sh(*args)
    out, err, status = Open3.capture3(@env, *args)
    raise "#{args.join(' ')}: #{err}" unless status.success?

    out.strip
  end

  def commit(repo, message)
    sh("git", "-C", repo, "add", "-A")
    sh("git", "-C", repo, "commit", "--quiet", "-m", message)
  end

  def shim(name, body)
    file = File.join(@shims, name)
    write(file, "#!/bin/zsh\n#{body}")
    FileUtils.chmod(0o755, file)
  end

  def write(file, text)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
  end
end

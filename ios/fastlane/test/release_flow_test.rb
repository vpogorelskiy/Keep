# frozen_string_literal: true

# Tests of fastlane/release_flow.rb (ADR 0068) against a temporary repository with a bare "origin": real
# `git tag`, `git fetch` and `git push`, nothing leaves the machine.
# Run from ios/: ruby fastlane/test/release_flow_test.rb

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../release_flow"

class ReleaseFlowNamesTest < Minitest::Test
  def test_version_from_branch
    assert_equal "1.0.0", ReleaseFlow.version_from_branch("release/ios-1.0.0")
    assert_equal "12.3.45", ReleaseFlow.version_from_branch("release/ios-12.3.45")
    assert_nil ReleaseFlow.version_from_branch("release/ios-1.0")
    assert_nil ReleaseFlow.version_from_branch("release/ios-1.0.0-rc")
    assert_nil ReleaseFlow.version_from_branch("main")
    assert_nil ReleaseFlow.version_from_branch("KEEP-180-Release-Flow")
  end

  def test_tag_names
    assert_equal "ios/1.0.0+42", ReleaseFlow.build_tag("1.0.0", 42)
    assert_equal "ios/v1.0.0", ReleaseFlow.approval_tag("1.0.0")
    assert_equal "release/ios-1.2.0", ReleaseFlow.branch("1.2.0")
  end

  def test_test_base_uses_the_pr_base_or_main
    assert_equal "origin/release/ios-1.0.0", ReleaseFlow.test_base(-> { "release/ios-1.0.0\n" })
    assert_equal "origin/main", ReleaseFlow.test_base(-> { "main" })
    assert_equal "origin/main", ReleaseFlow.test_base(-> { nil })
    assert_equal "origin/main", ReleaseFlow.test_base(-> { "" })
  end

  def test_test_base_without_a_pr_uses_the_tasks_base
    assert_equal "origin/skip", ReleaseFlow.test_base(-> {}, -> { "skip\n" })
    assert_equal "origin/main", ReleaseFlow.test_base(-> { "" }, -> { "main\n" })
    assert_equal "origin/main", ReleaseFlow.test_base(-> {}, -> {})
  end

  def test_test_base_prefers_the_pr_base_to_the_tasks
    assert_equal "origin/main", ReleaseFlow.test_base(-> { "main" }, -> { flunk "the PR already names the base" })
  end

  def test_release_branch_bases_test_locally
    assert_match(/release\/ios-1\.0\.0 have no Xcode Cloud run/, ReleaseFlow.local_tests_reason("origin/release/ios-1.0.0"))
    assert ReleaseFlow.local_tests_reason("release/ios-1.0.0")
    assert_nil ReleaseFlow.local_tests_reason("origin/main")
    assert_nil ReleaseFlow.local_tests_reason("origin/release-notes")
  end
end

# A clone of a bare origin with one commit on main.
module TempRepo
  def setup
    @dir = Dir.mktmpdir("release-flow")
    @origin = File.join(@dir, "origin.git")
    @work = File.join(@dir, "work")
    sh("git", "init", "--quiet", "--bare", "--initial-branch=main", @origin)
    sh("git", "clone", "--quiet", @origin, @work)
    git("config", "user.email", "test@example.com")
    git("config", "user.name", "Test")
    git("config", "commit.gpgsign", "false")
    git("config", "tag.gpgsign", "false")
    commit("first")
    git("push", "--quiet", "origin", "HEAD:main")
    @git = ReleaseFlow::Git.new(@work)
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def sh(*args)
    out, status = Open3.capture2e(*args)
    raise "#{args.join(' ')}: #{out}" unless status.success?

    out
  end

  def git(*args)
    sh("git", "-C", @work, *args)
  end

  def commit(name)
    File.write(File.join(@work, "#{name}.txt"), name)
    git("add", ".")
    git("commit", "--quiet", "-m", name)
    git("rev-parse", "HEAD").strip
  end

  def cut(version)
    git("checkout", "--quiet", "-b", "release/ios-#{version}")
    git("push", "--quiet", "-u", "origin", "release/ios-#{version}")
  end

  def origin_tags
    sh("git", "-C", @origin, "tag", "-l").lines.map(&:strip)
  end
end

class ReleaseFlowPreflightTest < Minitest::Test
  include TempRepo

  def test_pushed_release_branch_with_matching_version_passes
    cut("1.0.0")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    assert result.ok?, result.problems.join("\n")
    assert_equal "1.0.0", result.version
    assert_equal git("rev-parse", "HEAD").strip, result.sha
  end

  def test_refuses_a_branch_that_isnt_a_release_branch
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    refute result.ok?
    assert_match(/main isn't a release branch/, result.problems.join)
  end

  def test_refuses_a_version_that_differs_from_the_branch
    cut("1.0.0")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.1.0")
    assert_equal 1, result.problems.count
    assert_match(/MARKETING_VERSION is '1.1.0' but the branch is release\/ios-1.0.0/, result.problems.first)
  end

  def test_refuses_a_dirty_tree
    cut("1.0.0")
    File.write(File.join(@work, "first.txt"), "changed")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    assert_match(/uncommitted changes/, result.problems.join)
  end

  def test_refuses_unpushed_commits
    cut("1.0.0")
    commit("fix")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    assert_match(/isn't pushed/, result.problems.join)
  end

  def test_refuses_a_head_behind_origin
    cut("1.0.0")
    commit("fix")
    git("push", "--quiet", "origin", "release/ios-1.0.0")
    git("reset", "--quiet", "--hard", "HEAD~1")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    assert_match(/is behind origin/, result.problems.join)
  end

  def test_refuses_a_branch_that_was_never_pushed
    git("checkout", "--quiet", "-b", "release/ios-1.0.0")
    result = ReleaseFlow.preflight(git: @git, marketing_version: "1.0.0")
    assert_match(/Couldn't fetch release\/ios-1.0.0 from origin/, result.problems.join)
  end
end

class ReleaseFlowTagTest < Minitest::Test
  include TempRepo

  def test_tag_and_push_creates_an_annotated_tag_on_the_commit_and_pushes_it
    cut("1.0.0")
    built = git("rev-parse", "HEAD").strip
    commit("later")
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: built, message: "App Store build 42")
    assert_equal "tag", git("cat-file", "-t", "ios/1.0.0+42").strip
    assert_equal built, git("rev-parse", "ios/1.0.0+42^{commit}").strip
    assert_includes origin_tags, "ios/1.0.0+42"
  end

  def test_a_failed_push_names_the_manual_command_and_keeps_the_local_tag
    sha = git("rev-parse", "HEAD").strip
    git("remote", "set-url", "origin", File.join(@dir, "missing.git"))
    error = assert_raises(ReleaseFlow::Error) do
      ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: sha, message: "App Store build 42")
    end
    assert_match(/pushing it failed/, error.message)
    assert_includes error.message, "git push origin refs/tags/ios/1.0.0+42"
    assert_equal sha, @git.commit_of("refs/tags/ios/1.0.0+42")
  end

  def test_an_existing_tag_names_the_manual_commands
    sha = git("rev-parse", "HEAD").strip
    git("tag", "-a", "ios/1.0.0+42", "-m", "earlier")
    error = assert_raises(ReleaseFlow::Error) do
      ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: sha, message: "App Store build 42")
    end
    assert_match(/Couldn't create ios\/1.0.0\+42/, error.message)
    assert_includes error.message, "git push origin refs/tags/ios/1.0.0+42"
  end

  def test_tag_approved_tags_the_build_commit_not_the_branch_head
    cut("1.0.0")
    approved = git("rev-parse", "HEAD").strip
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: approved, message: "build 42")
    commit("fix after the upload")
    git("tag", "-d", "ios/1.0.0+42") # only origin has it, as on another machine

    status, tag, commit = ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "42")
    assert_equal [:created, "ios/v1.0.0", approved], [status, tag, commit]
    assert_includes origin_tags, "ios/v1.0.0"
    assert_equal approved, git("rev-parse", "ios/v1.0.0^{commit}").strip
  end

  def test_tag_approved_dry_run_tags_nothing
    sha = git("rev-parse", "HEAD").strip
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: sha, message: "build 42")
    assert_equal [:dry_run, "ios/v1.0.0", sha],
                 ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "42", dry_run: true)
    refute_includes origin_tags, "ios/v1.0.0"
  end

  def test_tag_approved_stops_without_the_build_tag
    error = assert_raises(ReleaseFlow::Error) do
      ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "42")
    end
    assert_match(/No tag ios\/1.0.0\+42/, error.message)
    refute_includes origin_tags, "ios/v1.0.0"
  end

  def test_tag_approved_is_done_when_the_tag_already_marks_that_commit
    sha = git("rev-parse", "HEAD").strip
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+42", commit: sha, message: "build 42")
    ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "42")
    assert_equal :exists, ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "42").first
  end

  def test_tag_approved_never_moves_a_tag_on_another_commit
    first = git("rev-parse", "HEAD").strip
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/v1.0.0", commit: first, message: "approved")
    second = commit("second")
    ReleaseFlow.tag_and_push(git: @git, tag: "ios/1.0.0+43", commit: second, message: "build 43")
    error = assert_raises(ReleaseFlow::Error) do
      ReleaseFlow.tag_approved(git: @git, version: "1.0.0", build_number: "43")
    end
    assert_match(/already marks #{first[0, 8]}/, error.message)
  end
end

# App Store Connect's appStoreVersions response, with the build included.
class FakeVersions
  def initialize(versions)
    @versions = versions
  end

  attr_reader :path

  def get(path)
    @path = path
    {
      "data" => @versions.map.with_index do |(version, state, build), index|
        item = { "id" => "v#{index}", "attributes" => { "versionString" => version, "appVersionState" => state } }
        item["relationships"] = { "build" => { "data" => build && { "type" => "builds", "id" => "b#{index}" } } }
        item
      end,
      "included" => @versions.each_with_index.filter_map do |(_, _, build), index|
        build && { "type" => "builds", "id" => "b#{index}", "attributes" => { "version" => build } }
      end
    }
  end
end

class ReleaseFlowApprovedBuildTest < Minitest::Test
  def test_reads_the_build_of_an_approved_version
    client = FakeVersions.new([["1.0.0", "PENDING_DEVELOPER_RELEASE", "42"]])
    assert_equal "42", ReleaseFlow.approved_build(client, "app", "1.0.0")
    assert_includes client.path, "/v1/apps/app/appStoreVersions?filter[versionString]=1.0.0"
    assert_includes client.path, "include=build"
  end

  def test_accepts_the_older_app_store_state
    client = Object.new
    def client.get(_path)
      { "data" => [{ "attributes" => { "versionString" => "1.0.0", "appStoreState" => "READY_FOR_SALE" },
                     "relationships" => { "build" => { "data" => { "id" => "b" } } } }],
        "included" => [{ "type" => "builds", "id" => "b", "attributes" => { "version" => "7" } }] }
    end
    assert_equal "7", ReleaseFlow.approved_build(client, "app", "1.0.0")
  end

  def test_refuses_a_version_in_review
    client = FakeVersions.new([["1.0.0", "WAITING_FOR_REVIEW", "42"]])
    error = assert_raises(ReleaseFlow::Error) { ReleaseFlow.approved_build(client, "app", "1.0.0") }
    assert_match(/is WAITING_FOR_REVIEW, not approved/, error.message)
  end

  def test_refuses_a_missing_version
    error = assert_raises(ReleaseFlow::Error) { ReleaseFlow.approved_build(FakeVersions.new([]), "app", "1.0.0") }
    assert_match(/no iOS version 1.0.0/, error.message)
  end

  def test_refuses_a_version_without_a_build
    client = FakeVersions.new([["1.0.0", "READY_FOR_DISTRIBUTION", nil]])
    error = assert_raises(ReleaseFlow::Error) { ReleaseFlow.approved_build(client, "app", "1.0.0") }
    assert_match(/has no build attached/, error.message)
  end
end

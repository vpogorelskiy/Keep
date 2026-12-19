# frozen_string_literal: true

# Tests of fastlane/xcode_cloud.rb against recorded-shape App Store Connect API responses.
# Run from ios/: ruby fastlane/test/xcode_cloud_test.rb

require "minitest/autorun"
require_relative "../xcode_cloud"

# Answers API requests from a table of path => responses (a list is consumed one response per call, the last
# one repeating). Records every request.
class FakeApi
  attr_reader :requests

  def initialize(routes)
    @routes = routes
    @requests = []
  end

  def call(method, url, _headers, body)
    path = URI(url).path
    @requests << [method, path, body && JSON.parse(body)]
    key = "#{method} #{path}"
    response = @routes.fetch(key) { raise "unexpected request #{key}" }
    response = response.length > 1 ? response.shift : response.first if response.is_a?(Array)
    status, payload = response
    [status, {}, payload.is_a?(String) ? payload : JSON.generate(payload)]
  end
end

class FakeClock
  attr_reader :now

  def initialize
    @now = Time.at(0)
  end

  def advance(seconds)
    @now += seconds
  end
end

module Fixtures
  SHA = "a" * 40
  NEW_SHA = "b" * 40

  module_function

  def run(id:, number:, sha: SHA, progress: "COMPLETE", status: nil, cancel_reason: nil)
    {
      "type" => "ciBuildRuns", "id" => id,
      "attributes" => {
        "number" => number, "sourceCommit" => { "commitSha" => sha }, "executionProgress" => progress,
        "completionStatus" => status, "cancelReason" => cancel_reason,
        "startedDate" => "2026-12-01T10:00:00Z", "finishedDate" => (progress == "COMPLETE" ? "2026-12-01T10:24:00Z" : nil)
      }
    }
  end

  def issue(type, message, path: nil, line: nil)
    attributes = { "issueType" => type, "message" => message }
    attributes["fileSource"] = { "path" => path, "lineNumber" => line } if path
    { "type" => "ciIssues", "id" => "issue-#{message.hash}", "attributes" => attributes }
  end

  def test_result(class_name, name, status, message: nil)
    { "type" => "ciTestResults", "id" => "#{class_name}.#{name}",
      "attributes" => { "className" => class_name, "name" => name, "status" => status, "message" => message } }
  end

  # Routes for a product with the "PR Tests" workflow whose run list holds `runs` and whose run "run-1"
  # answers polls with `polls`.
  def routes(runs:, polls: nil, issues: [], test_results: [], artifacts: nil)
    artifacts ||= [{ "type" => "ciArtifacts", "id" => "artifact-1",
                     "attributes" => { "fileType" => "RESULT_BUNDLE", "fileName" => "Tests.xcresult.zip",
                                       "downloadUrl" => "https://example.invalid/r.zip" } }]
    routes = {
      "GET /v1/ciProducts" => [[200, { "data" => [{ "id" => "product-1", "attributes" => { "name" => "Keep" } }] }]],
      "GET /v1/ciProducts/product-1/workflows" =>
        [[200, { "data" => [{ "id" => "workflow-1", "attributes" => { "name" => "PR Tests" } }] }]],
      "GET /v1/ciWorkflows/workflow-1/buildRuns" => runs.map { |list| [200, { "data" => list }] },
      "GET /v1/ciBuildRuns/run-1/actions" => [[200, { "data" => [{ "id" => "action-1", "attributes" => { "actionType" => "TEST" } }] }]],
      "GET /v1/ciBuildActions/action-1/issues" => [[200, { "data" => issues }]],
      "GET /v1/ciBuildActions/action-1/testResults" => [[200, { "data" => test_results }]],
      "GET /v1/ciBuildActions/action-1/artifacts" => [[200, { "data" => artifacts }]]
    }
    routes["GET /v1/ciBuildRuns/run-1"] = polls.map { |poll| [200, { "data" => poll }] } if polls
    routes
  end
end

class ClassifyTest < Minitest::Test
  def classify(status, cancel_reason = nil, issues = [])
    XcodeCloud.classify(Fixtures.run(id: "run-1", number: 1, status: status, cancel_reason: cancel_reason), issues)
  end

  def test_only_succeeded_passes
    assert classify("SUCCEEDED").passed?
    %w[FAILED ERRORED CANCELED SKIPPED SOMETHING_NEW].each do |status|
      refute classify(status).passed?, status
    end
  end

  def test_failed_is_a_failure_not_a_fallback
    assert classify("FAILED").failed?
  end

  def test_cancel_by_newer_build_is_superseded
    assert classify("CANCELED", "AUTOMATICALLY_BY_NEWER_BUILD").superseded?
  end

  def test_cancel_by_user_falls_back
    outcome = classify("CANCELED", "MANUALLY_BY_USER")
    assert outcome.fallback?
    assert_match(/cancelled by a user/, outcome.reason)
  end

  def test_cancel_without_reason_and_usage_limit_text_names_the_usage_limit
    issues = [Fixtures.issue("ERROR", "This build was canceled because Example reached the usage limit")]
    outcome = classify("CANCELED", nil, issues)
    assert outcome.fallback?
    assert_match(/usage limit reached/, outcome.reason)
  end

  def test_cancel_without_reason_or_issues_falls_back_without_guessing
    outcome = classify("CANCELED")
    assert outcome.fallback?
    assert_match(/reason not given/, outcome.reason)
  end

  def test_errored_and_skipped_and_unknown_fall_back
    assert classify("ERRORED", nil, [Fixtures.issue("ERROR", "Internal error")]).fallback?
    assert classify("SKIPPED").fallback?
    assert classify("SOMETHING_NEW").fallback?
  end
end

class ForcedLocalTest < Minitest::Test
  def test_option_and_environment_force_local
    assert_equal "local:true", XcodeCloud.forced_local_reason("true", {})
    assert_equal "ET_CLOUD_TESTS=off", XcodeCloud.forced_local_reason(nil, { "ET_CLOUD_TESTS" => "off" })
    assert_nil XcodeCloud.forced_local_reason(nil, {})
    assert_nil XcodeCloud.forced_local_reason("false", { "ET_CLOUD_TESTS" => "on" })
  end
end

class CloudTestsTest < Minitest::Test
  def setup
    @clock = FakeClock.new
    @logs = []
    @local_runs = []
    @downloads = []
    @head = Fixtures::SHA
  end

  def cloud_tests(routes, head: -> { @head }, covers: nil, **run_options)
    @api = FakeApi.new(routes)
    client = XcodeCloud::Client.new(token: -> { "jwt" }, http: @api, sleeper: ->(_seconds) {})
    runner = XcodeCloud::CloudTests.new(
      client: client, workflow_name: "PR Tests", product_name: nil, branch: "KEEP-1-Topic",
      head: head, covers: covers || ->(run_sha, head_sha) { run_sha == head_sha }, log: ->(level, message) { @logs << [level, message] }, output_dir: "/tmp/unused",
      local_run: ->(reason) { @local_runs << reason },
      sleeper: ->(seconds) { @clock.advance(seconds) }, clock: -> { @clock.now },
      download: ->(_url, directory, _name) { @downloads << directory; directory }
    )
    runner.run(**run_options)
  end

  def test_succeeded_run_passes_without_running_locally
    routes = Fixtures.routes(
      runs: [[Fixtures.run(id: "run-1", number: 7, status: "SUCCEEDED")]],
      test_results: [Fixtures.test_result("TagsTests", "testA", "SUCCESS")]
    )
    assert_equal :passed, cloud_tests(routes)
    assert_empty @local_runs
    assert_equal ["/tmp/unused/7"], @downloads
    assert(@logs.any? { |level, message| level == :success && message.include?("passed: 1 success") })
  end

  def test_failed_run_raises_with_the_failing_tests_and_does_not_run_locally
    routes = Fixtures.routes(
      runs: [[Fixtures.run(id: "run-1", number: 8, status: "FAILED")]],
      test_results: [Fixtures.test_result("TagsTests", "testA", "FAILURE", message: "XCTAssertEqual failed")],
      issues: [Fixtures.issue("TEST_FAILURE", "XCTAssertEqual failed", path: "Tags/TagTests.swift", line: 12)]
    )
    error = assert_raises(XcodeCloud::TestsFailed) { cloud_tests(routes) }
    assert_match(/run 8 failed \(1 failure\)/, error.message)
    assert_match(/TagsTests\.testA failed: XCTAssertEqual failed/, error.message)
    refute_match(/test_failure/, error.message, "a test failure is listed once, from the test results")
    assert_empty @local_runs
  end

  def test_failed_clone_step_prints_the_error_without_running_locally
    message = "Your source code changes conflict with changes made on the pull request target branch."
    routes = Fixtures.routes(
      runs: [[Fixtures.run(id: "run-1", number: 24, status: "FAILED")]],
      issues: [Fixtures.issue("ERROR", message)]
    )
    error = assert_raises(XcodeCloud::TestsFailed) { cloud_tests(routes) }
    assert_match(/no test results/, error.message)
    assert_includes error.message, "error: #{message}"
    assert_empty @local_runs
  end

  def test_usage_limit_cancel_runs_locally_and_never_passes
    routes = Fixtures.routes(
      runs: [[Fixtures.run(id: "run-1", number: 9, status: "CANCELED")]],
      issues: [Fixtures.issue("ERROR", "Example reached the usage limit for Xcode Cloud")]
    )
    assert_equal :local, cloud_tests(routes)
    assert_equal 1, @local_runs.length
    assert_match(/usage limit reached/, @local_runs.first)
  end

  def test_cancel_without_reason_runs_locally
    routes = Fixtures.routes(runs: [[Fixtures.run(id: "run-1", number: 10, status: "CANCELED")]])
    assert_equal :local, cloud_tests(routes)
    assert_match(/reason not given/, @local_runs.first)
  end

  def test_errored_run_runs_locally
    routes = Fixtures.routes(runs: [[Fixtures.run(id: "run-1", number: 11, status: "ERRORED")]])
    assert_equal :local, cloud_tests(routes)
    assert_match(/Xcode Cloud error/, @local_runs.first)
  end

  def test_api_outage_runs_locally
    routes = { "GET /v1/ciProducts" => [[503, { "errors" => [{ "title" => "Service Unavailable" }] }]] }
    assert_equal :local, cloud_tests(routes)
    assert_match(/HTTP 503/, @local_runs.first)
  end

  def test_timeout_runs_locally
    running = Fixtures.run(id: "run-1", number: 12, progress: "RUNNING")
    routes = Fixtures.routes(runs: [[running]], polls: [running])
    assert_equal :local, cloud_tests(routes, timeout_minutes: 5, poll_seconds: 60)
    assert_match(/no result after 5 min/, @local_runs.first)
  end

  def test_fallback_false_reports_without_running_locally
    routes = Fixtures.routes(runs: [[Fixtures.run(id: "run-1", number: 13, status: "CANCELED")]])
    error = assert_raises(XcodeCloud::NoResult) { cloud_tests(routes, fallback: false) }
    assert_match(/fallback:false/, error.message)
    assert_empty @local_runs
  end

  def test_refused_key_is_a_config_error_without_fallback
    routes = { "GET /v1/ciProducts" => [[403, { "errors" => [{ "title" => "Forbidden" }] }]] }
    error = assert_raises(XcodeCloud::ConfigError) { cloud_tests(routes) }
    assert_match(/App Manager or Admin/, error.message)
    assert_empty @local_runs
  end

  def test_rate_limit_waits_and_continues
    routes = Fixtures.routes(runs: [[Fixtures.run(id: "run-1", number: 14, status: "SUCCEEDED")]])
    routes["GET /v1/ciProducts"] = [[429, {}], routes["GET /v1/ciProducts"].first]
    assert_equal :passed, cloud_tests(routes)
  end

  def test_waits_for_the_pr_run_then_polls_it_to_completion
    running = Fixtures.run(id: "run-1", number: 15, progress: "RUNNING")
    done = Fixtures.run(id: "run-1", number: 15, status: "SUCCEEDED")
    routes = Fixtures.routes(runs: [[], [running]], polls: [running, done])
    assert_equal :passed, cloud_tests(routes)
    refute(@api.requests.any? { |method, _path, _body| method == "POST" }, "must not start a second run")
  end

  def test_starts_a_run_for_the_open_pr_when_none_appears
    routes = Fixtures.routes(runs: [[]], polls: [Fixtures.run(id: "run-1", number: 16, status: "SUCCEEDED")])
    routes["GET /v1/ciWorkflows/workflow-1/repository"] = [[200, { "data" => { "id" => "repo-1" } }]]
    routes["GET /v1/scmRepositories/repo-1/pullRequests"] = [[200, { "data" => [
      { "id" => "pr-9", "attributes" => { "sourceBranchName" => "KEEP-1-Topic", "isClosed" => false, "number" => 9 } }
    ] }]]
    routes["POST /v1/ciBuildRuns"] = [[201, { "data" => Fixtures.run(id: "run-1", number: 16, progress: "PENDING") }]]
    assert_equal :passed, cloud_tests(routes, appear_minutes: 1)
    _, _, body = @api.requests.find { |method, _path, _body| method == "POST" }
    assert_equal "pr-9", body.dig("data", "relationships", "pullRequest", "data", "id")
    assert_equal "workflow-1", body.dig("data", "relationships", "workflow", "data", "id")
  end

  def test_superseded_run_follows_the_newer_push
    old_run = Fixtures.run(id: "run-0", number: 17, status: "CANCELED", cancel_reason: "AUTOMATICALLY_BY_NEWER_BUILD")
    new_run = Fixtures.run(id: "run-1", number: 18, sha: Fixtures::NEW_SHA, status: "SUCCEEDED")
    routes = Fixtures.routes(runs: [[old_run], [new_run, old_run]])
    routes["GET /v1/ciBuildRuns/run-0/actions"] = [[200, { "data" => [] }]]
    heads = [Fixtures::SHA, Fixtures::NEW_SHA]
    result = cloud_tests(routes, head: -> { heads.length > 1 ? heads.shift : heads.first })
    assert_equal :passed, result
    assert_empty @local_runs
  end

  def test_branch_without_an_open_pr_is_a_config_error
    routes = Fixtures.routes(runs: [[]])
    routes["GET /v1/ciWorkflows/workflow-1/repository"] = [[200, { "data" => { "id" => "repo-1" } }]]
    routes["GET /v1/scmRepositories/repo-1/pullRequests"] = [[200, { "data" => [
      { "id" => "pr-8", "attributes" => { "sourceBranchName" => "KEEP-1-Topic", "isClosed" => true, "number" => 8 } }
    ] }]]
    error = assert_raises(XcodeCloud::ConfigError) { cloud_tests(routes, appear_minutes: 1) }
    assert_match(/no open PR/, error.message)
    refute(@api.requests.any? { |method, _path, _body| method == "POST" })
    assert_empty @local_runs
  end

  def test_uses_the_run_of_an_earlier_commit_that_covers_head
    earlier = Fixtures.run(id: "run-1", number: 20, sha: Fixtures::NEW_SHA, status: "SUCCEEDED")
    routes = Fixtures.routes(runs: [[earlier]])
    covers = ->(run_sha, head_sha) { run_sha == head_sha || run_sha == Fixtures::NEW_SHA }
    assert_equal :passed, cloud_tests(routes, covers: covers)
    refute(@api.requests.any? { |method, _path, _body| method == "POST" }, "must not start a run for HEAD")
  end

  def test_superseded_run_follows_the_newer_run_of_the_same_head
    old_run = Fixtures.run(id: "run-0", number: 21, status: "CANCELED", cancel_reason: "AUTOMATICALLY_BY_NEWER_BUILD")
    new_run = Fixtures.run(id: "run-1", number: 22, status: "SUCCEEDED")
    routes = Fixtures.routes(runs: [[old_run], [new_run, old_run]])
    routes["GET /v1/ciBuildRuns/run-0/actions"] = [[200, { "data" => [] }]]
    assert_equal :passed, cloud_tests(routes)
    assert_empty @local_runs
  end

  def test_superseded_run_without_a_newer_run_runs_locally
    old_run = Fixtures.run(id: "run-1", number: 23, status: "CANCELED", cancel_reason: "AUTOMATICALLY_BY_NEWER_BUILD")
    routes = Fixtures.routes(runs: [[old_run]])
    assert_equal :local, cloud_tests(routes, start: false, appear_minutes: 1)
    assert_match(/no Xcode Cloud run/, @local_runs.first)
  end
end

class StatusLinesTest < Minitest::Test
  NOW = Time.iso8601("2026-12-02T12:00:00Z")

  def run_entry(number, progress:, status: nil, cancel_reason: nil, started: nil, finished: nil, created: nil, pr: nil, branch: nil)
    relationships = { "workflow" => { "data" => { "type" => "ciWorkflows", "id" => "wf" } } }
    relationships["pullRequest"] = { "data" => { "type" => "scmPullRequests", "id" => pr } } if pr
    relationships["sourceBranchOrTag"] = { "data" => { "type" => "scmGitReferences", "id" => branch } } if branch
    {
      "type" => "ciBuildRuns", "id" => "run-#{number}",
      "attributes" => {
        "number" => number, "executionProgress" => progress, "completionStatus" => status,
        "cancelReason" => cancel_reason, "createdDate" => created, "startedDate" => started,
        "finishedDate" => finished, "sourceCommit" => { "commitSha" => "abcdef1234567890" }
      },
      "relationships" => relationships
    }
  end

  def page(*runs)
    {
      "data" => runs,
      "included" => [
        { "type" => "ciWorkflows", "id" => "wf", "attributes" => { "name" => "PR Tests" } },
        { "type" => "scmPullRequests", "id" => "pr-66",
          "attributes" => { "number" => 66, "sourceBranchName" => "KEEP-123-Xcode-Cloud-Tests" } },
        { "type" => "scmGitReferences", "id" => "ref-1", "attributes" => { "name" => "KEEP-130-Topic", "kind" => "BRANCH" } }
      ]
    }
  end

  def test_running_and_queued_runs_come_first_with_their_pr_and_elapsed_time
    lines = XcodeCloud.status_lines(page(
      run_entry(4, progress: "COMPLETE", status: "SUCCEEDED", started: "2026-12-02T09:00:00Z",
                   finished: "2026-12-02T10:48:00Z", pr: "pr-66"),
      run_entry(6, progress: "RUNNING", started: "2026-12-02T11:35:00Z", pr: "pr-66"),
      run_entry(7, progress: "PENDING", created: "2026-12-02T11:52:00Z", branch: "ref-1")
    ), now: NOW)
    assert_equal 3, lines.length
    assert_match(/\A#6 +RUNNING +25 min +PR #66 KEEP-123-Xcode-Cloud-Tests \(abcdef12\) PR Tests\z/, lines[0])
    assert_match(/\A#7 +PENDING +queued 8 min +KEEP-130-Topic \(abcdef12\) PR Tests\z/, lines[1])
    assert_match(/\A#4 +SUCCEEDED +108 min, 1 h ago +PR #66/, lines[2])
  end

  def test_cancel_reasons_are_spelled_out
    lines = XcodeCloud.status_lines(page(
      run_entry(1, progress: "COMPLETE", status: "CANCELED", cancel_reason: "AUTOMATICALLY_BY_NEWER_BUILD",
                   started: "2026-12-01T19:48:00Z", finished: "2026-12-01T19:48:15Z", pr: "pr-66"),
      run_entry(2, progress: "COMPLETE", status: "CANCELED", started: "2026-12-01T19:48:00Z",
                   finished: "2026-12-01T19:49:00Z", pr: "pr-66")
    ), now: NOW)
    assert_includes lines[0], "CANCELED (newer build)"
    never_started = XcodeCloud.status_lines(page(
      run_entry(3, progress: "COMPLETE", status: "CANCELED", cancel_reason: "AUTOMATICALLY_BY_NEWER_BUILD",
                   finished: "2026-12-02T11:30:00Z", pr: "pr-66")
    ), now: NOW)
    assert_includes never_started[0], "not started, 30 min ago"
    assert_match(/#2 +CANCELED +1 min, 16 h ago/, lines[1])
  end

  def test_active_only_leaves_out_finished_runs
    lines = XcodeCloud.status_lines(page(
      run_entry(4, progress: "COMPLETE", status: "FAILED", started: "2026-12-02T09:00:00Z",
                   finished: "2026-12-02T10:00:00Z", pr: "pr-66"),
      run_entry(5, progress: "RUNNING", started: "2026-12-02T11:00:00Z", pr: "pr-66")
    ), now: NOW, active_only: true)
    assert_equal 1, lines.length
    assert_includes lines[0], "#5"
  end
end

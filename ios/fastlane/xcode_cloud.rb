# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require "time"
require "fileutils"

# Finds, starts and waits for the Xcode Cloud run of a commit through the App Store Connect API, and decides
# what its outcome means (ADR 0054). Plain Ruby without fastlane, so `test/xcode_cloud_test.rb` can drive it
# with recorded API responses. The Fastfile's `cloud_tests` lane wires it to the API key and the local lanes.
module XcodeCloud
  API_ROOT = "https://api.appstoreconnect.apple.com"

  # A problem a local run wouldn't fix: missing key, missing role, unknown workflow. No fallback.
  class ConfigError < StandardError; end
  # The cloud couldn't give an answer: API down, rate limit for too long, no result in time. Fallback.
  class Unavailable < StandardError; end
  # The cloud run finished and tests or the build failed. No fallback: a local run would fail the same way.
  class TestsFailed < StandardError; end
  # The cloud gave no result and `fallback:false` kept the lane from running the tests locally.
  class NoResult < StandardError; end

  # What a finished run means for the lane. Only `:passed` lets the lane succeed without running locally.
  Outcome = Struct.new(:kind, :reason, keyword_init: true) do
    def passed? = kind == :passed
    def failed? = kind == :failed
    def superseded? = kind == :superseded
    def fallback? = kind == :fallback
  end

  USAGE_LIMIT_TEXT = /usage limit|compute hours/i

  # The Xcode Cloud product named `name`, or the only one there is. Shared by `cloud_tests` and `cloud_status`.
  def self.find_product(client, name)
    products = client.get_all("/v1/ciProducts", "limit" => "200")
    product =
      if name
        products.find { |candidate| candidate.dig("attributes", "name") == name }
      elsif products.one?
        products.first
      end
    return product if product

    names = products.map { |candidate| candidate.dig("attributes", "name") }
    raise ConfigError, "No Xcode Cloud product #{name ? "named #{name}" : 'chosen'} " \
                       "(found: #{names.empty? ? 'none' : names.join(', ')}). Set ET_XCODE_CLOUD_PRODUCT."
  end

  ACTIVE_PROGRESS = %w[PENDING RUNNING].freeze

  # Lines for `cloud_status`: one per run of a `/v1/ciProducts/{id}/buildRuns` page (newest first) fetched with
  # `include=workflow,pullRequest,sourceBranchOrTag`. Queued and running runs first, then finished ones.
  def self.status_lines(page, now:, active_only: false)
    included = (page["included"] || []).to_h { |item| [[item["type"], item["id"]], item["attributes"] || {}] }
    related = lambda do |run, name|
      data = run.dig("relationships", name, "data")
      data && included[[data["type"], data["id"]]]
    end
    runs = page.fetch("data", [])
    active, finished = runs.partition { |run| ACTIVE_PROGRESS.include?(run.dig("attributes", "executionProgress")) }
    rows = active + (active_only ? [] : finished)
    rows.map do |run|
      attributes = run["attributes"]
      pull_request = related.call(run, "pullRequest")
      branch = related.call(run, "sourceBranchOrTag")
      source =
        if pull_request
          "PR ##{pull_request['number']} #{pull_request['sourceBranchName']}"
        else
          branch ? branch["name"].to_s : "?"
        end
      workflow = related.call(run, "workflow")
      sha = attributes.dig("sourceCommit", "commitSha").to_s[0, 8]
      format("#%-4s %-24s %-16s %s (%s) %s",
             attributes["number"], status_text(attributes), timing_text(attributes, now), source, sha,
             workflow ? workflow["name"] : "").rstrip
    end
  end

  def self.status_text(attributes)
    progress = attributes["executionProgress"]
    return progress unless progress == "COMPLETE"

    case attributes["cancelReason"]
    when "AUTOMATICALLY_BY_NEWER_BUILD" then "CANCELED (newer build)"
    when "MANUALLY_BY_USER" then "CANCELED (by a user)"
    else attributes["completionStatus"].to_s
    end
  end

  # Running: time since start. Queued: time waiting. Finished: duration and how long ago.
  def self.timing_text(attributes, now)
    started = parse_time(attributes["startedDate"])
    finished = parse_time(attributes["finishedDate"])
    created = parse_time(attributes["createdDate"])
    case attributes["executionProgress"]
    when "RUNNING" then started ? "#{minutes(now - started)} min" : "running"
    when "PENDING" then created ? "queued #{minutes(now - created)} min" : "queued"
    else
      return "not started, #{ago(now - finished)}" if finished && !started
      return "" unless started && finished

      "#{minutes(finished - started)} min, #{ago(now - finished)}"
    end
  end

  def self.parse_time(value)
    value && Time.iso8601(value)
  rescue ArgumentError
    nil
  end

  def self.minutes(seconds)
    (seconds / 60.0).round
  end

  def self.ago(seconds)
    return "#{minutes(seconds)} min ago" if seconds < 3600
    return "#{(seconds / 3600.0).round} h ago" if seconds < 86_400

    "#{(seconds / 86_400.0).round} d ago"
  end

  # Why `cloud_tests` skips the cloud, or nil: `local:true` for one run, `ET_CLOUD_TESTS=off` for the machine.
  def self.forced_local_reason(local_option, env = ENV)
    return "local:true" if local_option.to_s == "true"
    return "ET_CLOUD_TESTS=#{env['ET_CLOUD_TESTS']}" if %w[off false 0 local].include?(env["ET_CLOUD_TESTS"].to_s.downcase)

    nil
  end

  # Maps a finished build run (`completionStatus`, `cancelReason`) and its issues to an outcome. The API has
  # no cancel reason for the usage limit: a cancel that is neither a newer build's nor a user's is Apple's.
  def self.classify(run, issues)
    attributes = run.fetch("attributes")
    messages = issues.map { |issue| issue.dig("attributes", "message") }.compact.uniq
    details = messages.empty? ? "" : ": #{messages.join(' | ')}"
    case attributes["completionStatus"]
    when "SUCCEEDED"
      Outcome.new(kind: :passed, reason: "passed")
    when "FAILED"
      Outcome.new(kind: :failed, reason: "tests or build failed")
    when "CANCELED"
      case attributes["cancelReason"]
      when "AUTOMATICALLY_BY_NEWER_BUILD"
        Outcome.new(kind: :superseded, reason: "cancelled by a newer build of the same branch")
      when "MANUALLY_BY_USER"
        Outcome.new(kind: :fallback, reason: "cancelled by a user in App Store Connect")
      else
        if messages.any? { |message| message.match?(USAGE_LIMIT_TEXT) }
          Outcome.new(kind: :fallback, reason: "cancelled by Xcode Cloud: usage limit reached#{details}")
        else
          Outcome.new(kind: :fallback, reason: "cancelled by Xcode Cloud, reason not given#{details}")
        end
      end
    when "ERRORED"
      Outcome.new(kind: :fallback, reason: "Xcode Cloud error#{details}")
    when "SKIPPED"
      Outcome.new(kind: :fallback, reason: "skipped by the workflow's start conditions")
    else
      Outcome.new(kind: :fallback, reason: "unknown completion status #{attributes['completionStatus'].inspect}")
    end
  end

  # App Store Connect API client. `token` returns a current JWT; `http` takes (method, url, headers, body)
  # and returns [status, headers, body] (tests pass a fake).
  class Client
    RATE_LIMIT_RETRIES = 10
    RATE_LIMIT_WAIT_SECONDS = 60
    MAX_PAGES = 20

    def initialize(token:, http: method(:net_http), sleeper: ->(seconds) { sleep(seconds) }, log: ->(_message) {})
      @token = token
      @http = http
      @sleeper = sleeper
      @log = log
    end

    def get(path, params = {})
      request("GET", url(path, params))
    end

    # Follows `links.next`; returns every item of `data`.
    def get_all(path, params = {})
      items = []
      next_url = url(path, params)
      MAX_PAGES.times do
        page = request("GET", next_url)
        items.concat(page.fetch("data", []))
        next_url = page.dig("links", "next")
        break unless next_url
      end
      items
    end

    def post(path, body)
      request("POST", url(path, {}), JSON.generate(body))
    end

    private

    def url(path, params)
      return path if path.start_with?("http")

      query = params.empty? ? "" : "?#{URI.encode_www_form(params)}"
      "#{API_ROOT}#{path}#{query}"
    end

    def request(method, url, body = nil)
      attempts = 0
      loop do
        headers = { "Authorization" => "Bearer #{@token.call}", "Content-Type" => "application/json" }
        begin
          status, response_headers, response_body = @http.call(method, url, headers, body)
        rescue SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => e
          raise Unavailable, "App Store Connect API unreachable (#{e.class}: #{e.message})"
        end
        case status
        when 200..299
          return response_body.to_s.empty? ? {} : JSON.parse(response_body)
        when 429
          attempts += 1
          raise Unavailable, "App Store Connect API rate limit still hit after #{attempts} tries" if attempts > RATE_LIMIT_RETRIES

          wait = (response_headers || {}).fetch("retry-after", RATE_LIMIT_WAIT_SECONDS).to_i
          @log.call("App Store Connect rate limit; waiting #{wait}s")
          @sleeper.call(wait)
        when 401, 403
          raise ConfigError,
                "App Store Connect refused the API key (HTTP #{status}: #{error_detail(response_body)}). " \
                "The key needs the App Manager or Admin role to read and start Xcode Cloud builds."
        when 500..599
          raise Unavailable, "App Store Connect API error HTTP #{status}: #{error_detail(response_body)}"
        else
          raise ConfigError, "App Store Connect API HTTP #{status} for #{method} #{url}: #{error_detail(response_body)}"
        end
      end
    end

    def error_detail(body)
      errors = JSON.parse(body.to_s).fetch("errors", [])
      errors.map { |error| [error["title"], error["detail"]].compact.join(": ") }.join("; ")
    rescue JSON::ParserError
      body.to_s[0, 200]
    end

    def net_http(method, url, headers, body)
      uri = URI(url)
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 30, read_timeout: 60) do |http|
        request = method == "POST" ? Net::HTTP::Post.new(uri) : Net::HTTP::Get.new(uri)
        headers.each { |key, value| request[key] = value }
        request.body = body if body
        response = http.request(request)
        [response.code.to_i, response.each_header.to_h, response.body]
      end
    end
  end

  # One `cloud_tests` run: find or start the run of `head_sha`, wait, report. `local_run` runs the same
  # selection locally and is called for every fallback outcome; it raises when the local tests fail.
  class CloudTests
    MAX_SUPERSEDED = 5
    # A full run (every unit and UI test) takes 43-50 min with parallel UI suites (ADR 0056), 108 min without.
    DEFAULT_TIMEOUT_MINUTES = 150
    RUN_FIELDS = "number,createdDate,startedDate,finishedDate,sourceCommit,executionProgress," \
                 "completionStatus,startReason,cancelReason,isPullRequestBuild"

    def initialize(client:, workflow_name:, product_name:, branch:, head:, local_run:, log:, output_dir:,
                   covers: ->(run_sha, head_sha) { run_sha == head_sha },
                   sleeper: ->(seconds) { sleep(seconds) }, clock: -> { Time.now }, download: nil)
      @client = client
      @workflow_name = workflow_name
      @product_name = product_name
      @branch = branch
      @head = head # callable: the branch's current HEAD sha
      # callable(run commit, HEAD): whether a run of that commit tested HEAD's code (the same commit, or an
      # ancestor with no test-relevant change since, e.g. only backlog commits on top)
      @covers = covers
      @local_run = local_run
      @log = log # callable(level, message), level :info / :important / :error / :success
      @output_dir = output_dir
      @sleeper = sleeper
      @clock = clock
      @download = download || method(:download_and_unzip)
    end

    # Returns :passed (cloud) or :local (fallback ran and passed). Raises TestsFailed, ConfigError, or
    # whatever `local_run` raises.
    def run(start: true, fallback: true, timeout_minutes: DEFAULT_TIMEOUT_MINUTES, appear_minutes: 3, poll_seconds: 60)
      superseded = []
      loop do
        sha = @head.call
        outcome, build_run = wait_for(sha, skip: superseded, start: start, timeout_minutes: timeout_minutes,
                                           appear_minutes: appear_minutes, poll_seconds: poll_seconds)
        return finish(outcome, build_run, fallback) unless outcome.superseded?

        superseded << build_run["id"]
        raise Unavailable, "#{superseded.length} runs in a row were replaced by newer builds" if superseded.length > MAX_SUPERSEDED

        say(:important, "Run #{build_run['attributes']['number']} was replaced by a newer build; looking for the newer run")
      end
    rescue Unavailable => e
      fall_back(e.message, fallback)
    end

    private

    def say(level, message)
      @log.call(level, message)
    end

    def fall_back(reason, fallback)
      raise NoResult, "Xcode Cloud gave no result (#{reason}). fallback:false, so nothing ran locally" unless fallback


      say(:important, "Xcode Cloud gave no result: #{reason}")
      say(:important, "Running the affected tests locally instead")
      @local_run.call(reason)
      :local
    end

    # Returns [Outcome, build run] once the newest run covering `sha` (other than the `skip` ids) is complete.
    def wait_for(sha, skip:, start:, timeout_minutes:, appear_minutes:, poll_seconds:)
      workflow = find_workflow
      build_run = find_run(workflow, sha, skip)
      appear_deadline = @clock.call + (appear_minutes * 60)
      while build_run.nil? && @clock.call < appear_deadline
        say(:info, "No Xcode Cloud run for #{sha[0, 8]} yet; waiting for the push to the PR to start one")
        @sleeper.call(poll_seconds)
        build_run = find_run(workflow, sha, skip)
      end
      if build_run.nil?
        raise Unavailable, "no Xcode Cloud run for #{sha[0, 8]} after #{appear_minutes} min (start:false)" unless start

        build_run = start_run(workflow)
      end
      run_sha = build_run.dig("attributes", "sourceCommit", "commitSha").to_s
      covering = run_sha.empty? || run_sha == sha ? "" : " (#{run_sha[0, 8]}, nothing test-relevant changed since)"
      say(:info, "Xcode Cloud run #{build_run['attributes']['number']} (#{@workflow_name}) for #{sha[0, 8]}#{covering}")

      deadline = @clock.call + (timeout_minutes * 60)
      last_progress = nil
      loop do
        progress = build_run.dig("attributes", "executionProgress")
        if progress != last_progress
          say(:info, "Run #{build_run['attributes']['number']}: #{progress}")
          last_progress = progress
        end
        break if progress == "COMPLETE"
        raise Unavailable, "no result after #{timeout_minutes} min (run #{build_run['attributes']['number']} still #{progress})" if @clock.call >= deadline

        @sleeper.call(poll_seconds)
        build_run = @client.get("/v1/ciBuildRuns/#{build_run['id']}", "fields[ciBuildRuns]" => RUN_FIELDS).fetch("data")
      end
      [XcodeCloud.classify(build_run, run_issues(build_run)), build_run]
    end

    def find_workflow
      product = XcodeCloud.find_product(@client, @product_name)
      workflows = @client.get_all("/v1/ciProducts/#{product['id']}/workflows", "limit" => "200")
      workflow = workflows.find { |candidate| candidate.dig("attributes", "name") == @workflow_name }
      return workflow if workflow

      names = workflows.map { |candidate| candidate.dig("attributes", "name") }
      raise ConfigError, "No Xcode Cloud workflow named #{@workflow_name} (found: #{names.join(', ')}). " \
                         "Create it as ADR 0054 describes, or set ET_XCODE_CLOUD_WORKFLOW."
    end

    def find_run(workflow, sha, skip = [])
      runs = @client.get("/v1/ciWorkflows/#{workflow['id']}/buildRuns",
                         "sort" => "-number", "limit" => "50", "fields[ciBuildRuns]" => RUN_FIELDS).fetch("data", [])
      runs.find do |candidate|
        next false if skip.include?(candidate["id"])

        run_sha = candidate.dig("attributes", "sourceCommit", "commitSha")
        run_sha && @covers.call(run_sha, sha)
      end
    end

    # Starts the workflow for the branch's open PR. The workflow starts on PRs only (ADR 0054), so a branch
    # without one can't be tested in the cloud.
    def start_run(workflow)
      repository = @client.get("/v1/ciWorkflows/#{workflow['id']}/repository").fetch("data")
      pull_request = @client.get_all("/v1/scmRepositories/#{repository['id']}/pullRequests", "limit" => "200").find do |candidate|
        attributes = candidate["attributes"]
        attributes["sourceBranchName"] == @branch && !attributes["isClosed"]
      end
      unless pull_request
        raise ConfigError, "#{@branch} has no open PR, and #{@workflow_name} runs on PRs only. Open the draft PR " \
                           "first (backlog-task skill, step Work), or run the tests locally: cloud_tests local:true"
      end

      body = {
        "data" => {
          "type" => "ciBuildRuns",
          "relationships" => {
            "workflow" => { "data" => { "type" => "ciWorkflows", "id" => workflow["id"] } },
            "pullRequest" => { "data" => { "type" => "scmPullRequests", "id" => pull_request["id"] } }
          }
        }
      }
      say(:info, "Starting #{@workflow_name} for PR ##{pull_request.dig('attributes', 'number')}")
      @client.post("/v1/ciBuildRuns", body).fetch("data")
    end

    def actions(build_run)
      @actions ||= {}
      @actions[build_run["id"]] ||= @client.get_all("/v1/ciBuildRuns/#{build_run['id']}/actions", "limit" => "200")
    end

    def run_issues(build_run)
      actions(build_run).flat_map do |action|
        @client.get_all("/v1/ciBuildActions/#{action['id']}/issues", "limit" => "200")
      end
    end

    def test_results(build_run)
      actions(build_run).flat_map do |action|
        @client.get_all("/v1/ciBuildActions/#{action['id']}/testResults", "limit" => "200")
      end
    end

    def finish(outcome, build_run, fallback)
      number = build_run.dig("attributes", "number")
      say(:info, "Run #{number} took #{duration(build_run)}")
      return fall_back("run #{number} #{outcome.reason}", fallback) if outcome.fallback?

      results = test_results(build_run)
      bundles = download_result_bundles(build_run)
      bundles.each { |path| say(:info, "Result bundle: #{path}") }
      counts = results.group_by { |result| result.dig("attributes", "status") }.transform_values(&:count)
      summary = counts.sort.map { |status, count| "#{count} #{status.downcase}" }.join(", ")
      if outcome.passed?
        say(:success, "Xcode Cloud run #{number} passed: #{summary.empty? ? 'no test results' : summary}")
        return :passed
      end

      failures = results.select { |result| %w[FAILURE MIXED].include?(result.dig("attributes", "status")) }
      lines = failures.map { |result| describe_test(result) }
      # Test failures also come as TEST_FAILURE issues; only the other errors (build, clone) add anything.
      lines += run_issues(build_run)
               .select { |issue| issue.dig("attributes", "issueType") == "ERROR" }
               .map { |issue| describe_issue(issue) }
      raise TestsFailed, "Xcode Cloud run #{number} failed (#{summary.empty? ? 'no test results' : summary}):\n#{lines.uniq.join("\n")}"
    end

    def describe_test(result)
      attributes = result["attributes"]
      location = attributes["fileSource"] ? "#{attributes['fileSource']['path']}:#{attributes['fileSource']['lineNumber']}: " : ""
      "#{location}#{attributes['className']}.#{attributes['name']} failed: #{attributes['message']}".strip
    end

    def describe_issue(issue)
      attributes = issue["attributes"]
      location = attributes["fileSource"] ? "#{attributes['fileSource']['path']}:#{attributes['fileSource']['lineNumber']}: " : ""
      "#{location}#{attributes['issueType'].downcase}: #{attributes['message']}"
    end

    def duration(build_run)
      started = build_run.dig("attributes", "startedDate")
      finished = build_run.dig("attributes", "finishedDate")
      return "unknown time" unless started && finished

      minutes = ((Time.iso8601(finished) - Time.iso8601(started)) / 60.0).round(1)
      "#{minutes} min (started #{started})"
    rescue ArgumentError
      "unknown time"
    end

    def download_result_bundles(build_run)
      directory = File.join(@output_dir, build_run.dig("attributes", "number").to_s)
      FileUtils.rm_rf(directory)
      artifacts = actions(build_run).flat_map do |action|
        @client.get_all("/v1/ciBuildActions/#{action['id']}/artifacts", "limit" => "200")
      end
      bundles = artifacts.select { |artifact| artifact.dig("attributes", "fileType") == "RESULT_BUNDLE" }
      say(:important, "Run #{build_run.dig('attributes', 'number')} has no result bundle") if bundles.empty?
      bundles.filter_map do |artifact|
        @download.call(artifact.dig("attributes", "downloadUrl"), directory, artifact.dig("attributes", "fileName"))
      rescue StandardError => e
        say(:important, "Couldn't download #{artifact.dig('attributes', 'fileName')}: #{e.message}")
        nil
      end
    end

    # Artifacts are zip files; each is unpacked into its own folder under `directory`, which it returns.
    def download_and_unzip(url, directory, file_name)
      target = File.join(directory, File.basename(file_name, ".zip"))
      FileUtils.mkdir_p(target)
      zip = File.join(directory, file_name)
      uri = URI(url)
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 30, read_timeout: 300) do |http|
        http.request(Net::HTTP::Get.new(uri)) do |response|
          raise "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

          File.open(zip, "wb") { |file| response.read_body { |chunk| file.write(chunk) } }
        end
      end
      system("ditto", "-x", "-k", zip, target, exception: true)
      FileUtils.rm_f(zip)
      target
    end
  end
end

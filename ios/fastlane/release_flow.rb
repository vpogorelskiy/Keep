# frozen_string_literal: true

# The git side of App Store releases (ADR 0068): which branch and version may be uploaded, the tags that mark
# each upload and the approved build, and the App Store Connect lookup of the approved build. Plain Ruby, so
# fastlane/test/release_flow_test.rb can run it against a temporary repository.

require "open3"
require "shellwords"

module ReleaseFlow
  BRANCH_PREFIX = "release/ios-"
  TAG_PREFIX = "ios/"
  VERSION_PATTERN = /\A\d+\.\d+\.\d+\z/.freeze
  # A version in one of these states has been approved by App Review (appVersionState, or the older
  # appStoreState); the build it carries is the one Apple saw.
  APPROVED_STATES = %w[
    ACCEPTED
    PENDING_APPLE_RELEASE
    PENDING_DEVELOPER_RELEASE
    PROCESSING_FOR_APP_STORE
    PROCESSING_FOR_DISTRIBUTION
    READY_FOR_DISTRIBUTION
    READY_FOR_SALE
    REPLACED_WITH_NEW_VERSION
    DEVELOPER_REMOVED_FROM_SALE
    REMOVED_FROM_SALE
  ].freeze

  class Error < StandardError; end

  # git in one repository. `output` raises with git's message; `run` returns [stdout, stderr, success].
  class Git
    attr_reader :root

    def initialize(root)
      @root = root
    end

    def run(*args)
      out, err, status = Open3.capture3("git", "-C", @root, *args)
      [out, err, status.success?]
    end

    def output(*args)
      out, err, ok = run(*args)
      raise Error, "git #{args.join(' ')} failed: #{err.strip}" unless ok

      out
    end

    # The commit `ref` points to, or nil when there's no such ref.
    def commit_of(ref)
      out, _err, ok = run("rev-parse", "--verify", "--quiet", "#{ref}^{commit}")
      ok ? out.strip : nil
    end
  end

  module_function

  def valid_version?(version)
    VERSION_PATTERN.match?(version.to_s)
  end

  # "release/ios-1.0.0" → "1.0.0"; nil for any other branch.
  def version_from_branch(branch)
    return nil unless branch.to_s.start_with?(BRANCH_PREFIX)

    version = branch.delete_prefix(BRANCH_PREFIX)
    valid_version?(version) ? version : nil
  end

  def branch(version)
    "#{BRANCH_PREFIX}#{version}"
  end

  # The tag on the commit an App Store upload was built from: "ios/1.0.0+42".
  def build_tag(version, build_number)
    "#{TAG_PREFIX}#{version}+#{build_number}"
  end

  # The tag on the commit of the build App Review approved: "ios/v1.0.0".
  def approval_tag(version)
    "#{TAG_PREFIX}v#{version}"
  end

  Preflight = Struct.new(:branch, :version, :sha, :problems, keyword_init: true) do
    def ok?
      problems.empty?
    end
  end

  # What stands in the way of uploading HEAD: a dirty tree, a branch other than release/ios-<x.y.z>, a
  # branch version that differs from MARKETING_VERSION, or a HEAD that isn't the branch's head on origin
  # (unpushed, or behind). Fetches the branch from origin; changes nothing else.
  def preflight(git:, marketing_version:)
    problems = []
    dirty = git.output("status", "--porcelain").strip
    problems << "The worktree has uncommitted changes; the build must match a commit:\n#{dirty}" unless dirty.empty?

    branch = git.output("rev-parse", "--abbrev-ref", "HEAD").strip
    sha = git.output("rev-parse", "HEAD").strip
    version = version_from_branch(branch)
    if version.nil?
      problems << "#{branch} isn't a release branch. Upload from #{BRANCH_PREFIX}<x.y.z> (/ios-release cut, ADR 0068)."
      return Preflight.new(branch: branch, version: nil, sha: sha, problems: problems)
    end
    unless marketing_version == version
      problems << "MARKETING_VERSION is '#{marketing_version}' but the branch is #{branch}. " \
                  "The version is set on main before the cut (ios/Config/Shared.xcconfig, ADR 0068)."
    end

    problems.concat(remote_problems(git, branch, sha))
    Preflight.new(branch: branch, version: version, sha: sha, problems: problems)
  end

  def remote_problems(git, branch, sha)
    _out, err, ok = git.run("fetch", "--quiet", "origin", "+refs/heads/#{branch}:refs/remotes/origin/#{branch}")
    return ["Couldn't fetch #{branch} from origin (#{err.strip}). Push it first: git push -u origin #{branch}"] unless ok

    remote = git.commit_of("refs/remotes/origin/#{branch}")
    return [] if remote == sha

    _out, _err, behind = git.run("merge-base", "--is-ancestor", sha, remote)
    if behind
      ["HEAD #{sha[0, 8]} is behind origin/#{branch} (#{remote[0, 8]}). Pull first: git pull --ff-only"]
    else
      ["HEAD #{sha[0, 8]} isn't pushed (origin/#{branch} is #{remote[0, 8]}). Push it first: git push origin #{branch}"]
    end
  end

  # Creates the annotated `tag` on `commit` and pushes it. Raises with the commands to finish by hand: the
  # build it marks is already uploaded by then.
  def tag_and_push(git:, tag:, commit:, message:)
    push = "git push origin refs/tags/#{tag}"
    _out, err, ok = git.run("tag", "-a", tag, "-m", message, commit)
    unless ok
      raise Error, "Couldn't create #{tag} on #{commit[0, 8]} (#{err.strip}). By hand:\n" \
                   "  git tag -a #{tag.shellescape} -m #{message.lines.first.to_s.strip.shellescape} #{commit}\n  #{push}"
    end
    _out, err, ok = git.run("push", "origin", "refs/tags/#{tag}")
    raise Error, "Created #{tag} on #{commit[0, 8]}, but pushing it failed (#{err.strip}). By hand:\n  #{push}" unless ok

    tag
  end

  # The build number App Review approved for `version`, from App Store Connect. Raises when the version
  # doesn't exist, isn't approved (naming its state) or carries no build.
  def approved_build(client, app_id, version)
    body = client.get("/v1/apps/#{app_id}/appStoreVersions?filter[versionString]=#{version}" \
                      "&filter[platform]=IOS&include=build")
    item = (body || {}).fetch("data", []).find { |entry| entry.dig("attributes", "versionString") == version }
    raise Error, "App Store Connect has no iOS version #{version}." unless item

    state = item.dig("attributes", "appVersionState") || item.dig("attributes", "appStoreState")
    unless APPROVED_STATES.include?(state)
      raise Error, "Version #{version} is #{state}, not approved yet. Run this after App Review approves it."
    end

    build_id = item.dig("relationships", "build", "data", "id")
    build = body.fetch("included", []).find { |entry| entry["type"] == "builds" && entry["id"] == build_id }
    raise Error, "Version #{version} (#{state}) has no build attached in App Store Connect." unless build

    build.dig("attributes", "version").to_s
  end

  # Tags the commit of `version`'s approved build (`ios/<version>+<build>`) with `ios/v<version>` and pushes
  # it. Returns [:created | :exists, tag, commit]. `dry_run:` finds the commit and tags nothing.
  def tag_approved(git:, version:, build_number:, dry_run: false)
    _out, err, ok = git.run("fetch", "--quiet", "origin", "+refs/tags/#{TAG_PREFIX}*:refs/tags/#{TAG_PREFIX}*")
    raise Error, "Couldn't fetch the #{TAG_PREFIX}* tags from origin (#{err.strip})." unless ok

    source = build_tag(version, build_number)
    commit = git.commit_of("refs/tags/#{source}")
    unless commit
      raise Error, "No tag #{source}: build #{build_number} wasn't uploaded by `fastlane release`, or its tag " \
                   "wasn't pushed. Find the commit it was built from and tag it first:\n" \
                   "  git tag -a #{source} -m 'App Store build #{build_number}' <commit> && git push origin refs/tags/#{source}"
    end

    tag = approval_tag(version)
    existing = git.commit_of("refs/tags/#{tag}")
    if existing
      return [:exists, tag, commit] if existing == commit

      raise Error, "#{tag} already marks #{existing[0, 8]}, not #{commit[0, 8]} (#{source}). Tags are never moved; " \
                   "check which build was approved."
    end
    return [:dry_run, tag, commit] if dry_run

    tag_and_push(git: git, tag: tag, commit: commit,
                 message: "Keep #{version} (build #{build_number}), approved by App Review")
    [:created, tag, commit]
  end

  # The ref `cloud_tests`, `affected_tests` and `lint` diff against: the open PR's base branch (a release branch
  # for review fixes, `skip` for a skip task), else the base of the branch's task, else origin/main. `pr_base`
  # runs `gh pr view`, `task_base` scripts/task_base_branch.py (`lint` runs before the PR exists); both return
  # a branch name or nil.
  def test_base(pr_base, task_base = -> {})
    base = pr_base.call.to_s.strip
    base = task_base.call.to_s.strip if base.empty?
    base.empty? ? "origin/main" : "origin/#{base}"
  end

  # Why `cloud_tests` runs locally for this base, or nil: Xcode Cloud's PR Tests run only on PRs into main,
  # so a review fix (a PR into a release branch) is tested on the Mac.
  def local_tests_reason(base)
    name = base.to_s.strip.sub(%r{\Aorigin/}, "")
    name.start_with?(BRANCH_PREFIX) ? "PRs into #{name} have no Xcode Cloud run (ADR 0068)" : nil
  end
end

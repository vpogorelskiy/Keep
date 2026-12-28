# frozen_string_literal: true

# Tests of fastlane/android_release.rb (ADR 0084); nothing leaves the machine.
# Run from android/: ruby fastlane/test/android_release_test.rb

require "minitest/autorun"
require "tmpdir"
require_relative "../android_release"

class AndroidReleaseTest < Minitest::Test
  FakeGit = Struct.new(:status) do
    def output(*)
      status
    end
  end

  def setup
    @dir = Dir.mktmpdir
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def reserve(play:, floor: 1, timeout: 5)
    AndroidRelease.reserve_version_code(dir: @dir, package_name: "app", floor: floor, timeout: timeout) { play }
  end

  def test_skip_env_reads_values_and_ignores_comments
    path = File.join(@dir, "Skip.env")
    File.write(path, "// MARKETING_VERSION = 9\nMARKETING_VERSION = 0.0.1\n")
    assert_equal "0.0.1", AndroidRelease.skip_env(path, "MARKETING_VERSION")
    assert_raises(AndroidRelease::Error) { AndroidRelease.skip_env(path, "MISSING") }
  end

  def test_reserves_above_play_the_last_reservation_and_skip_env
    assert_equal 6, reserve(play: 5)
    assert_equal 7, reserve(play: 5)
    assert_equal 11, reserve(play: 10)
    assert_equal 21, reserve(play: 0, floor: 20)
  end

  def test_play_error_reserves_nothing
    assert_raises(RuntimeError) do
      AndroidRelease.reserve_version_code(dir: @dir, package_name: "app", floor: 1) { raise "offline" }
    end
    assert_equal 2, reserve(play: 0)
  end

  def test_broken_reservation_stops
    File.write(File.join(@dir, "version-code-app.txt"), "x")
    error = assert_raises(AndroidRelease::Error) { reserve(play: 0) }
    assert_match(/version-code-app\.txt is 'x'/, error.message)
  end

  def test_code_over_plays_limit_stops
    assert_raises(AndroidRelease::Error) { reserve(play: AndroidRelease::MAX_VERSION_CODE) }
  end

  def test_held_lock_times_out
    File.open(File.join(@dir, "version-code-app.lock"), "w") do |lock|
      lock.flock(File::LOCK_EX)
      error = assert_raises(AndroidRelease::Error) { reserve(play: 0, timeout: 0.1) }
      assert_match(/No version code reserved/, error.message)
    end
  end

  def test_missing_secrets_are_named
    error = assert_raises(AndroidRelease::Error) { AndroidRelease.upload_key(@dir, keychain: -> { "pw" }) }
    assert_match(/upload-key\.p12/, error.message)
    error = assert_raises(AndroidRelease::Error) { AndroidRelease.service_account(@dir) }
    assert_match(/play-service-account\.json/, error.message)

    File.write(File.join(@dir, "upload-key.p12"), "")
    error = assert_raises(AndroidRelease::Error) { AndroidRelease.upload_key(@dir, keychain: -> {}) }
    assert_match(/Keychain/, error.message)
  end

  def test_upload_key_environment
    File.write(File.join(@dir, "upload-key.p12"), "")
    environment = AndroidRelease.upload_key(@dir, keychain: -> { "pw" }).environment
    assert_equal "pw", environment["KEEP_UPLOAD_KEYSTORE_PASSWORD"]
    assert_equal "upload", environment["KEEP_UPLOAD_KEY_ALIAS"]
  end

  def test_dirty_tree_stops
    AndroidRelease.ensure_clean(FakeGit.new("\n"))
    assert_raises(AndroidRelease::Error) { AndroidRelease.ensure_clean(FakeGit.new(" M file\n")) }
  end

  def test_tag
    assert_equal "android/0.0.1+42", AndroidRelease.tag("0.0.1", 42)
  end
end

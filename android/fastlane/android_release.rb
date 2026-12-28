# frozen_string_literal: true

# The parts of an Android release that need neither Fastlane nor Play (ADR 0084): the version in Skip.env, the upload
# key, the version code reservation and the upload's tag. Plain Ruby, tested by fastlane/test/android_release_test.rb.

require "fileutils"
require "open3"

module AndroidRelease
  TAG_PREFIX = "android/"
  KEYCHAIN_SERVICE = "keep-android-upload-key"
  KEY_ALIAS = "upload"
  # Play's upper limit for a version code.
  MAX_VERSION_CODE = 2_100_000_000

  class Error < StandardError; end

  UploadKey = Struct.new(:keystore, :password, keyword_init: true) do
    def environment
      {
        "KEEP_UPLOAD_KEYSTORE" => keystore,
        "KEEP_UPLOAD_KEYSTORE_PASSWORD" => password,
        "KEEP_UPLOAD_KEY_ALIAS" => KEY_ALIAS
      }
    end
  end

  module_function

  # The value of `key` in Skip.env ("KEY = value" lines, `//` comments).
  def skip_env(path, key)
    value = File.read(path)[/^#{Regexp.escape(key)}[ \t]*=[ \t]*(\S+)[ \t]*$/, 1]
    raise Error, "No #{key} in #{path}" unless value

    value
  end

  def whole_number(text, what)
    number = Integer(text.to_s.strip, 10)
    raise ArgumentError unless number.between?(0, MAX_VERSION_CODE)

    number
  rescue ArgumentError
    raise Error, "#{what} is '#{text.to_s.strip}', not a version code (a whole number up to #{MAX_VERSION_CODE})"
  end

  def service_account(secrets_dir)
    path = File.join(secrets_dir, "play-service-account.json")
    return path if File.file?(path)

    raise Error, "No Play service account key at #{path} (android/README.md, Play Console setup)"
  end

  def upload_key(secrets_dir, keychain: method(:keychain_password))
    keystore = File.join(secrets_dir, "upload-key.p12")
    unless File.file?(keystore)
      raise Error, "No upload key at #{keystore}. Restore it from its backup; before the first upload to Play, " \
                   "create one with android/scripts/create-upload-key.sh"
    end

    password = keychain.call.to_s
    if password.empty?
      raise Error, "The Keychain has no readable password '#{KEYCHAIN_SERVICE}' for #{keystore}. Restore it from its " \
                   "backup, or unlock the Keychain"
    end
    UploadKey.new(keystore: keystore, password: password)
  end

  def keychain_password
    out, _err, status = Open3.capture3("security", "find-generic-password", "-s", KEYCHAIN_SERVICE, "-w")
    status.success? ? out.strip : nil
  end

  # Uncommitted changes would make the upload's tag a lie.
  def ensure_clean(git)
    dirty = git.output("status", "--porcelain").strip
    raise Error, "The worktree has uncommitted changes; an upload must match a commit:\n#{dirty}" unless dirty.empty?
  end

  # Reserves the next version code machine-wide: the highest of Play, the last reservation on this Mac and Skip.env,
  # plus 1. The block reads Play's highest; when it raises, nothing is reserved. A code that's never uploaded leaves a
  # gap, which Play accepts.
  def reserve_version_code(dir:, package_name:, floor:, timeout: 300)
    FileUtils.mkdir_p(dir)
    path = File.join(dir, "version-code-#{package_name}.txt")
    File.open(File.join(dir, "version-code-#{package_name}.lock"), File::RDWR | File::CREAT, 0o644) do |lock|
      wait_for(lock, timeout)
      reserved = File.exist?(path) ? whole_number(File.read(path), "The reservation in #{path}") : 0
      code = whole_number([yield, reserved, floor].max + 1, "The next version code")
      temp = "#{path}.#{Process.pid}.tmp"
      File.write(temp, "#{code}\n")
      File.rename(temp, path)
      code
    end
  rescue SystemCallError => e
    raise Error, "Can't reserve a version code in #{dir} (#{e.message})"
  end

  def wait_for(lock, timeout)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
    until lock.flock(File::LOCK_EX | File::LOCK_NB)
      if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        raise Error, "Another run has held #{lock.path} for #{timeout}s. No version code reserved."
      end

      sleep(0.2)
    end
  end

  # "android/0.0.1+42", on the commit the upload was built from.
  def tag(version, code)
    "#{TAG_PREFIX}#{version}+#{code}"
  end
end

# frozen_string_literal: true

require "json"
require "open3"
require_relative "changelog_guard"

# Docs: docs/contributing/TECHNICAL.md.
#
# The command line of the changelog check. It reads the paths changed since the merge base of
# BASE and HEAD, with what is not committed yet, and the changelog of the checkout, and asks
# ChangelogGuard whether the change owes a line under "## Unreleased".
#
# Exit codes: 0 passed, 1 a shipped file changed with no new line, 2 usage or git error.
class ChangelogCheck
  USAGE = "usage: changelog-check BASE"
  CHANGELOG = "CHANGELOG.md"
  HEADING = ChangelogGuard::HEADING
  NOTHING_SHIPPED = "Changelog check passed: no file the release ships changed."
  ADVICE = "Add one line under #{HEADING} that says what changes for a user, in the style of the lines already there.".freeze

  # Raised when the check cannot read what it compares.
  class Unreadable < StandardError; end

  # "1 file", "2 files".
  def self.count(number, noun) = "#{number} #{noun}#{"s" unless number == 1}"

  def initialize(root: Dir.pwd, out: $stdout, err: $stderr, git: ->(*args) { Open3.capture2e("git", "-C", root, *args) })
    @root = root
    @out = out
    @err = err
    @git = git
  end

  def call(argv)
    return usage unless argv.size == 1

    found = result(merge_base(argv.first))
    found.ok? ? passed(found.added) : failed(found.shipped)
  rescue Unreadable => error
    @err.puts "Changelog check: #{error.message}"
    2
  end

  private

  def usage
    @err.puts USAGE
    2
  end

  def result(base)
    ChangelogGuard.check(changed: changed(base), files:, base: git("show", "#{base}:#{CHANGELOG}").to_s, head: read(CHANGELOG))
  end

  def merge_base(ref)
    git("merge-base", ref, "HEAD")&.strip or raise Unreadable, "cannot find the merge base of #{ref} and HEAD"
  end

  # Both sides of a move, so a file moved out of a shipped folder still counts.
  def changed(base) = git("diff", "--name-only", "--no-renames", base).to_s.split("\n")

  def files
    JSON.parse(read("package.json")).fetch("files")
  rescue JSON::ParserError, KeyError
    raise Unreadable, "cannot read the files list of package.json"
  end

  def read(name)
    path = File.join(@root, name)
    File.exist?(path) ? File.read(path) : ""
  end

  def git(*args)
    output, status = @git.call(*args)
    output if status.success?
  end

  def passed(added)
    @out.puts(added.empty? ? NOTHING_SHIPPED : "Changelog check passed: #{CHANGELOG} has #{self.class.count(added.size, "new line")} under #{HEADING}.")
    0
  end

  def failed(shipped)
    @err.puts "Changelog check failed: this change touches #{self.class.count(shipped.size, "file")} the release ships " \
              "and adds no line under #{HEADING} in #{CHANGELOG}:", *shipped.map { |path| "  #{path}" }, ADVICE
    1
  end
end

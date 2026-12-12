# frozen_string_literal: true

require_relative "changelog_change"

# Docs: docs/contributing/TECHNICAL.md.
#
# The command line of the changelog check: asks ChangelogChange whether the change since the merge
# base of BASE and HEAD owes a line under "## Unreleased" in CHANGELOG.md, and says so.
#
# Exit codes: 0 passed, 1 a shipped file changed with no new line, 2 usage or git error.
class ChangelogCheck
  USAGE = "usage: changelog-check BASE"
  HEADING = ChangelogGuard::HEADING
  CHANGELOG = ChangelogChange::CHANGELOG
  NOTHING_SHIPPED = "Changelog check passed: no file the release ships changed."
  ADVICE = "Add one line under #{HEADING} that says what changes for a user, in the style of the lines already there.".freeze

  # "1 file", "2 files".
  def self.count(number, noun) = "#{number} #{noun}#{"s" unless number == 1}"

  def initialize(out: $stdout, err: $stderr, change: ChangelogChange.new(Dir.pwd))
    @out = out
    @err = err
    @change = change
  end

  def call(argv)
    return usage unless argv.size == 1

    found = @change.check(argv.first)
    found.ok? ? passed(found.added) : failed(found.shipped)
  rescue ChangelogChange::Unreadable => error
    @err.puts "Changelog check: #{error.message}"
    2
  end

  private

  def usage
    @err.puts USAGE
    2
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

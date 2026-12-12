# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require_relative "support/changelog_repository"
require_relative "../bin/lib/changelog_check"

# The command line of the changelog check: what it prints and the exit code, for each answer of
# the change it is given, and the script over a throwaway git repository.
class ChangelogCheckTest < Minitest::Test
  include ChangelogRepository

  SCRIPT = File.expand_path("../bin/changelog-check", __dir__)
  FAILED = <<~TEXT
    Changelog check failed: this change touches 2 files the release ships and adds no line under ## Unreleased in CHANGELOG.md:
      PLASTIC.md
      lib/a.rb
    Add one line under ## Unreleased that says what changes for a user, in the style of the lines already there.
  TEXT

  # Stands in for ChangelogChange: answers each base with one result, or raises one error.
  FakeChange = Struct.new(:answer) do
    def check(_ref) = answer.is_a?(Exception) ? raise(answer) : answer
  end

  def setup
    @out = StringIO.new
    @err = StringIO.new
  end

  def teardown = @repo && FileUtils.rm_rf(@repo)

  def check(answer, argv = ["main"]) = ChangelogCheck.new(out: @out, err: @err, change: FakeChange.new(answer)).call(argv)

  def result(shipped: [], added: []) = ChangelogGuard::Result.new(shipped:, added:)

  def test_a_change_to_no_shipped_file_passes_and_says_so
    assert_equal 0, check(result)
    assert_equal "Changelog check passed: no file the release ships changed.\n", @out.string
    assert_empty @err.string
  end

  def test_a_shipped_change_with_one_new_line_passes_and_counts_it
    assert_equal 0, check(result(shipped: %w[lib/a.rb], added: ["- A new change."]))
    assert_equal "Changelog check passed: CHANGELOG.md has 1 new line under ## Unreleased.\n", @out.string
    assert_empty @err.string
  end

  def test_two_new_lines_are_counted_in_the_plural
    check(result(added: ["- One.", "- Two."]))

    assert_includes @out.string, "has 2 new lines under"
  end

  def test_a_shipped_change_with_no_line_fails_and_names_each_shipped_file
    assert_equal 1, check(result(shipped: %w[PLASTIC.md lib/a.rb]))
    assert_empty @out.string
    assert_equal FAILED, @err.string
  end

  def test_one_shipped_file_is_named_in_the_singular
    check(result(shipped: %w[lib/a.rb]))

    assert_includes @err.string, "touches 1 file the release ships"
  end

  def test_a_change_it_cannot_read_is_an_error
    assert_equal 2, check(ChangelogChange::Unreadable.new("cannot find the merge base of nowhere and HEAD"))
    assert_empty @out.string
    assert_equal "Changelog check: cannot find the merge base of nowhere and HEAD\n", @err.string
  end

  def test_a_call_without_a_base_is_a_usage_error
    assert_equal 2, check(result, [])
    assert_equal "usage: changelog-check BASE\n", @err.string
  end

  def test_the_script_reads_the_repository_it_runs_in_and_exits_with_the_code_of_the_check
    make_repository
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")

    out, err, status = ChildProcess.capture3("ruby", SCRIPT, "main", chdir: @repo)

    assert_equal [1, ""], [status.exitstatus, out]
    assert_includes err, "  lib/a.rb\n"
  end
end

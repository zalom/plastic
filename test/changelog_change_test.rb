# frozen_string_literal: true

require "minitest/autorun"
require_relative "support/changelog_repository"
require_relative "../bin/lib/changelog_change"

# What the changelog check reads from a throwaway git repository: the paths changed since the
# merge base of BASE and HEAD, the files list of package.json, and the changelog on both sides.
class ChangelogChangeTest < Minitest::Test
  include ChangelogRepository

  def setup = make_repository

  def teardown = FileUtils.rm_rf(@repo)

  def check(ref = "main") = ChangelogChange.new(@repo, git: runner).check(ref)

  def test_a_change_to_no_shipped_file_names_no_shipped_file
    write("test/a_test.rb", "# a test\n")
    commit("a test")

    assert_predicate check, :ok?
    assert_empty check.shipped
  end

  def test_a_shipped_change_with_a_new_line_under_unreleased_passes
    write("lib/a.rb", "A = 2\n")
    add_line
    commit("a change with its line")

    assert_equal ["- A new change."], check.added
    assert_predicate check, :ok?
  end

  def test_a_shipped_change_with_no_line_names_each_shipped_file
    write("lib/a.rb", "A = 2\n")
    write("PLASTIC.md", "# Plastic\n")
    write("test/a_test.rb", "# a test\n")
    commit("a change with no line")

    refute_predicate check, :ok?
    assert_equal %w[PLASTIC.md lib/a.rb], check.shipped
  end

  def test_a_shipped_file_moved_out_of_a_shipped_folder_still_counts
    FileUtils.mkdir_p(File.join(@repo, "tools"))
    git("mv", "lib/a.rb", "tools/a.rb")
    commit("a move")

    assert_equal %w[lib/a.rb], check.shipped
  end

  def test_a_line_added_on_the_base_after_the_branch_was_cut_does_not_count
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")
    git("checkout", "-q", "main")
    add_line
    commit("a line on the base")
    git("checkout", "-q", "work")

    refute_predicate check, :ok?
  end

  def test_a_line_written_but_not_committed_counts
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")
    add_line

    assert_predicate check, :ok?
  end

  def test_a_shipped_change_that_deletes_the_changelog_adds_no_line
    write("lib/a.rb", "A = 2\n")
    git("rm", "-q", "CHANGELOG.md")
    commit("a change that drops the changelog")

    refute_predicate check, :ok?
  end

  def test_an_unknown_base_cannot_be_read
    error = assert_raises(ChangelogChange::Unreadable) { check("nowhere") }

    assert_equal "cannot find the merge base of nowhere and HEAD", error.message
  end

  def test_a_package_json_with_no_files_list_cannot_be_read
    write("package.json", "{}")

    error = assert_raises(ChangelogChange::Unreadable) { check }

    assert_equal "cannot read the files list of package.json", error.message
  end
end

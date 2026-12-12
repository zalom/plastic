# frozen_string_literal: true

require "minitest/autorun"
require_relative "../bin/lib/changelog_guard"

# A change to a file the release ships owes a line under "## Unreleased" in CHANGELOG.md.
class ChangelogGuardTest < Minitest::Test
  FILES = %w[lib/ exe/ docs/help/ PLASTIC.md].freeze
  BASE = <<~TEXT
    # Changelog

    ## Unreleased

    - An earlier change.

    ## 3.0.1

    - A released change.
  TEXT

  def check(changed, head: BASE, base: BASE) = ChangelogGuard.check(changed:, files: FILES, base:, head:)

  def added(line, under: "## Unreleased") = BASE.sub("#{under}\n\n", "#{under}\n\n#{line}\n")

  def test_a_change_to_no_shipped_file_passes_without_a_line
    result = check(%w[test/a_test.rb docs/usage/b.md bin/lib/c.rb .github/workflows/test.yml README.md])

    assert_predicate result, :ok?
    assert_empty result.shipped
  end

  def test_a_change_under_a_listed_folder_with_no_line_fails_and_names_the_file
    result = check(%w[test/a_test.rb lib/plastic/a.rb])

    refute_predicate result, :ok?
    assert_equal %w[lib/plastic/a.rb], result.shipped
  end

  def test_a_change_to_a_listed_file_with_no_line_fails
    refute_predicate check(%w[PLASTIC.md]), :ok?
  end

  def test_a_change_to_install_sh_with_no_line_fails
    assert_equal %w[install.sh], check(%w[install.sh]).shipped
  end

  def test_a_folder_entry_names_only_paths_inside_that_folder
    assert_predicate check(%w[docs/helpers.md library/a.rb]), :ok?
  end

  def test_the_shipped_files_are_listed_in_order
    assert_equal %w[exe/plastic lib/a.rb], check(%w[lib/a.rb exe/plastic]).shipped
  end

  def test_a_shipped_change_with_a_new_line_under_unreleased_passes
    result = check(%w[lib/plastic/a.rb], head: added("- A new change."))

    assert_predicate result, :ok?
    assert_equal ["- A new change."], result.added
  end

  def test_a_line_added_under_a_version_heading_does_not_count
    refute_predicate check(%w[lib/plastic/a.rb], head: added("- A new change.", under: "## 3.0.1")), :ok?
  end

  def test_a_line_removed_from_unreleased_does_not_count
    refute_predicate check(%w[lib/plastic/a.rb], head: BASE.sub("- An earlier change.\n", "")), :ok?
  end

  def test_a_reworded_line_under_unreleased_counts_as_added
    assert_predicate check(%w[lib/plastic/a.rb], head: BASE.sub("An earlier change.", "An earlier change, reworded.")), :ok?
  end

  def test_a_changelog_with_no_unreleased_heading_adds_no_line
    head = BASE.sub("## Unreleased", "## Next")

    assert_empty check(%w[lib/plastic/a.rb], head:).added
  end

  def test_a_first_unreleased_section_counts_every_line_as_added
    assert_predicate check(%w[lib/plastic/a.rb], base: "", head: added("- A new change.")), :ok?
  end
end

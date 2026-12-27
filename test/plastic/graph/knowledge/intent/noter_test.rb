# frozen_string_literal: true

require_relative "../../../../test_helper"
require "plastic/graph/knowledge/intent/noter"

class IntentNoterTest < Minitest::Test
  def problem(label, text) = Plastic::Graph::Knowledge::Intent::Noter.problem(label, text)

  def test_a_one_line_note_has_no_problem
    assert_nil problem("Report", "a line")
  end

  def test_a_note_with_a_line_break_names_the_problem
    assert_equal "the note is one line; it holds a line break", problem("Report", "a\nb")
  end

  def test_a_note_with_any_line_break_names_the_problem
    breaks = ["\r", "\r\n", "\v", "\f", "\u0085", " ", " "]

    assert_equal ["the note is one line; it holds a line break"] * breaks.size, breaks.map { |found| problem("Report", "a#{found}b") }
  end

  def test_a_verification_line_is_read_without_its_asterisks_as_outcome_md_reads_it
    assert_equal ["the Approved line takes the form '<person> on <YYYY-MM-DD>'", nil],
      [problem("Approved", "*Approved* by the owner on 2026-12-12"), problem("Approved", "**the owner** on 2026-12-12")]
  end

  def test_a_verification_line_in_its_form_has_no_problem
    assert_nil problem("Committed", "plastic/1 at abc1234")
  end

  def test_a_verification_line_with_a_placeholder_names_its_form
    assert_equal "the Committed line takes the form '<branch> at <commit>'", problem("Committed", "<branch> at <commit>")
  end

  def test_each_verification_line_out_of_its_form_names_the_text_without_its_label
    expected = {
      "Merged" => "the Merged line takes the form '<branch> into <base> at <commit or pull request>'",
      "Committed" => "the Committed line takes the form '<branch> at <commit>'",
      "Delivered" => "the Delivered line takes the form 'resources/output/<path> because <reason>'",
      "Approved" => "the Approved line takes the form '<person> on <YYYY-MM-DD>'",
      "Abandoned" => "the Abandoned line takes the form 'superseded by intent <id>' or 'dropped because <reason>'"
    }

    assert_equal expected, expected.keys.to_h { |label| [label, problem(label, "pending")] }
  end

  def test_a_verification_line_without_a_form_takes_any_text
    assert_nil problem("Pull request", "none, a direct commit")
  end
end

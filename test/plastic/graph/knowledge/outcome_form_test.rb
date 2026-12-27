# frozen_string_literal: true

require_relative "../../../test_helper"

class KnowledgeOutcomeFormTest < Plastic::TestCase
  Form = Plastic::Graph::Knowledge::OutcomeForm

  def test_a_merge_names_its_branch_and_its_commit
    assert_equal [true, false], [Form.in_form?("Merged", "alpha into main at 4f2a9c1"), Form.in_form?("Merged", "pending at PR #57")]
  end

  # Done criterion c3 of intent 546: plastic intent note writes a Merged line only with its branch, and an older line
  # that names only the base still counts when outcome.md is read.
  def test_a_merged_note_needs_its_branch_and_an_older_line_without_one_still_counts
    values = ["alpha into main at 4f2a9c1", "main at 4f2a9c1"]

    assert_equal [[true, true], [false, true]], values.map { |value| [Form.note_in_form?("Merged", value), Form.in_form?("Merged", value)] }
  end

  def test_a_note_of_any_other_label_takes_the_form_the_reader_takes
    values = { "Committed" => "main at 4f2a9c1", "Approved" => "the owner on 2026-12-12", "Delivered" => "resources/output/files because x" }

    assert_equal [true] * 3, values.map { |label, text| Form.note_in_form?(label, text) }
  end

  def test_an_approval_names_a_person_and_a_date
    assert_equal [true, false], [Form.in_form?("Approved", "Jev on 2026-11-14"), Form.in_form?("Approved", "<person> on <YYYY-MM-DD>")]
  end

  def test_text_that_starts_with_its_own_label_is_out_of_form_for_every_label
    values = {
      "Merged" => "alpha into main at 4f2a9c1",
      "Committed" => "main at 4f2a9c1",
      "Delivered" => "resources/output/files because x",
      "Approved" => "the owner on 2026-12-12",
      "Abandoned" => "superseded by intent 12"
    }

    assert_equal [[true, false]] * 5, values.map { |label, text| [Form.in_form?(label, text), Form.in_form?(label, "#{label}: #{text}")] }
  end

  def test_an_approval_that_starts_with_its_label_in_another_case_or_spacing_is_out_of_form
    assert_equal [false, false], [Form.in_form?("Approved", "approved: the owner on 2026-12-12"), Form.in_form?("Approved", "Approved : the owner on 2026-12-12")]
  end

  def test_text_that_opens_with_its_label_word_in_any_other_way_is_out_of_form_for_every_label
    texts = {
      "Merged" => "into main at 4f2a9c1",
      "Committed" => "at 4f2a9c1",
      "Delivered" => "resources/output/files because x",
      "Approved" => "by the owner on 2026-12-12",
      "Abandoned" => "superseded by intent 12"
    }
    openings = ["\t: ", " ", " - ", " — ", "\t", "- ", "– ", "— "]

    assert_equal [[false] * openings.size] * 5, texts.map { |label, text| openings.map { |opening| Form.in_form?(label, "#{label}#{opening}#{text}") } }
  end

  def test_the_label_word_with_a_dash_right_after_it_and_nothing_more_is_out_of_form
    labels = %w[Merged Committed Delivered Approved Abandoned]

    assert_equal [false] * 15, labels.product(%w[- – —]).map { |label, dash| Form.in_form?(label, "#{label}#{dash}") }
  end

  def test_the_three_approvals_the_review_found_are_out_of_form
    values = ["Approved\t: the owner on 2026-12-12", "Approved by the owner on 2026-12-12", "approved - the owner on 2026-12-12"]

    assert_equal [false, false, false], values.map { |value| Form.in_form?("Approved", value) }
  end

  def test_text_that_carries_its_label_word_later_or_a_name_that_starts_with_it_stays_in_form
    values = [["Approved", "the owner on 2026-12-12, Approved: in person"], ["Approved", "approved-by-board on 2026-12-12"],
      ["Merged", "merged-fix into main at 4f2a9c1"], ["Committed", "committed/v2 at 4f2a9c1"]]

    assert_equal [true] * 4, values.map { |label, text| Form.in_form?(label, text) }
  end

  def test_a_text_reads_as_outcome_md_reads_it_with_every_asterisk_deleted
    assert_equal "Approved by the owner on 2026-12-12", Form.unmarked("**Approved** by *the owner* on 2026-12-12")
  end

  def test_the_form_shown_for_a_label_is_its_template
    assert_equal "Approved: <person> on <YYYY-MM-DD>", Form.shown("Approved")
  end

  def test_a_direct_commit_names_its_branch_and_a_commit_of_seven_to_forty_hex_characters
    values = ["main at 4f2a9c1", "main at `4f2a9c1`", "main at 4f2a9c", "main at PR #57", "not yet at 4f2a9c1", "<branch> at <commit>"]

    assert_equal [true, true, false, false, false, false], values.map { |value| Form.in_form?("Committed", value) }
  end

  def test_delivered_files_name_a_path_under_resources_output_and_a_reason
    values = ["resources/output/files/resume.pdf because the resume lives outside version control",
      "`resources/output/files` because the files are not code", "resources/output/files/resume.pdf",
      "resume.pdf because it is a document", "n/a resources/output/files/x because y", "resources/output/<path> because <reason>"]

    assert_equal [true, true, false, false, false, false], values.map { |value| Form.in_form?("Delivered", value) }
  end

  def test_the_forms_shown_for_a_commit_and_delivered_files_are_their_templates
    assert_equal ["Committed: <branch> at <commit>", "Delivered: resources/output/<path> because <reason>"], [Form.shown("Committed"), Form.shown("Delivered")]
  end

  def test_the_text_forms_leave_out_the_label_that_the_note_command_writes
    assert_equal ["'<branch> into <base> at <commit or pull request>'", "'superseded by intent <id>' or 'dropped because <reason>'"],
      [Form.text_forms("Merged"), Form.text_forms("Abandoned")]
  end

  def test_the_line_forms_keep_the_label_that_a_line_of_outcome_md_holds
    assert_equal "'Abandoned: superseded by intent <id>' or 'Abandoned: dropped because <reason>'", Form.shown_forms("Abandoned")
  end

  def test_the_note_commands_pass_the_text_without_its_label
    assert_equal ["plastic intent note 5 'superseded by intent <id>' --kind Abandoned or plastic intent note 5 'dropped because <reason>' --kind Abandoned",
      "plastic intent note 5 '<link or number>' --kind 'Pull request'"], [Form.note_commands("Abandoned", 5), Form.note_commands("Pull request", 5)]
  end

  def test_the_label_word_followed_by_any_character_that_does_not_continue_a_name_is_out_of_form
    texts = { "Merged" => "into main at 4f2a9c1", "Committed" => "at 4f2a9c1", "Delivered" => "resources/output/files because x",
              "Approved" => "by the owner on 2026-12-12", "Abandoned" => "superseded by intent 12" }
    endings = ["_ ", "` ", "\" ", "’ ", ", ", ". ", "; ", "–", "—", "- ", ": "]

    assert_equal [[false] * endings.size] * 5, texts.map { |label, text| endings.map { |ending| Form.in_form?(label, "#{label}#{ending}#{text}") } }
  end

  def test_the_label_word_wrapped_in_marks_is_out_of_form
    wrapped = ["_Merged_ into main at 4f2a9c1", "`Merged` into main at 4f2a9c1", "\"Merged\" into main at 4f2a9c1", "(`Merged`) into main at 4f2a9c1"]

    assert_equal [false] * 4, wrapped.map { |value| Form.in_form?("Merged", value) }
  end

  def test_the_label_word_after_any_leading_unicode_white_space_is_out_of_form
    spaces = [" ", " ", "　", " ", "   "]

    assert_equal [false] * 5, spaces.map { |space| Form.in_form?("Approved", "#{space}Approved by the owner on 2026-12-12") }
  end

  def test_a_name_that_only_starts_with_the_label_word_stays_in_form
    values = [["Merged", "merged-fix into main at 4f2a9c1"], ["Merged", "merged_code_paths into main at 4f2a9c1"],
      ["Merged", "merged.v2 into main at 4f2a9c1"], ["Merged", "mergedfix into main at 4f2a9c1"], ["Committed", "committed/v2 at 4f2a9c1"],
      ["Merged", "`merged-fix` into main at 4f2a9c1"], ["Approved", "Merged code paths on 2026-12-12"]]

    assert_equal [true] * 7, values.map { |label, text| Form.in_form?(label, text) }
  end

  def test_the_path_of_delivered_files_is_read_without_its_code_marks
    assert_equal ["resources/output/files", "resources/output/files/a.pdf"],
      [Form.delivered_path("`resources/output/files` because x"), Form.delivered_path("resources/output/files/a.pdf because x")]
  end
end

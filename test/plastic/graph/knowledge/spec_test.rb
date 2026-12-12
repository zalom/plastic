# frozen_string_literal: true

require_relative "../../../test_helper"

class KnowledgeSpecTest < Plastic::TestCase
  Spec = Plastic::Graph::Knowledge::Spec

  def setup
    super
    @intent = open_intent
  end

  def spec(body)
    write("#{@intent.dir}/spec.md", body)
    sync_up
    Spec.new(retrieval, "1")
  end

  def test_done_criteria_are_the_bullets_under_the_heading_without_their_boxes
    read = spec("# Spec\n\n## Done criteria\n- [ ] One\n* [x] Two\nnot a bullet\n\n## Notes\n- Other\n")

    assert_equal %w[One Two], read.done_criteria
  end

  def test_an_acceptance_heading_holds_the_criteria_too
    assert_equal ["It ships"], spec("### Acceptance Criteria\n- It ships\n").done_criteria
  end

  def test_a_section_of_only_none_counts_zero
    assert_empty spec("## Open questions\n- None\n").open_decisions
  end

  def test_open_decisions_are_the_bullets_under_open_questions
    assert_equal ["Which store?"], spec("## Open Questions\n- Which store?\n").open_decisions
  end

  def test_goal_lines_keep_plain_lines_and_strip_bullet_dashes
    assert_equal ["Make it fast", "Keep it small"], spec("## Goal\n\nMake it fast\n- Keep it small\n").goal_lines
  end

  def test_an_intent_with_no_spec_has_no_criteria_and_no_decisions
    read = Spec.new(retrieval, "1")

    assert_equal [[], [], []], [read.done_criteria, read.open_decisions, read.goal_lines]
  end

  def sections(read) = [read.goal_lines, read.done_criteria, read.open_decisions, read.constraints]

  def test_the_untouched_template_holds_no_goal_no_criterion_no_decision_and_no_constraint
    read = spec(UNWRITTEN_SPEC)

    assert_equal [[[], [], [], []], false], [sections(read), read.written?]
  end

  def test_the_older_template_with_a_dash_in_its_alternatives_line_and_no_last_newline_is_unwritten_too
    read = spec(UNWRITTEN_SPEC.sub(": not chosen", " — not chosen").chomp)

    assert_equal [[[], [], [], []], false], [sections(read), read.written?]
  end

  def test_a_template_with_one_written_line_reads_as_written
    read = spec(UNWRITTEN_SPEC.sub("- [ ] ...", "- [ ] [c1] It ships"))

    assert_equal [["[c1] It ships"], true], [read.done_criteria, read.written?]
  end

  def test_the_marker_below_the_first_three_lines_is_text_so_the_spec_reads_as_written
    read = spec("# Spec: Quote\n\n## Goals\n- ...\n\n## Acceptance Criteria\n- [ ] ...\n\n<!-- plastic:placeholder -->\n")

    assert_equal [["..."], true], [read.done_criteria, read.written?]
  end

  def test_an_intent_with_no_spec_has_no_written_spec
    refute_predicate Spec.new(retrieval, "1"), :written?
  end

  def keyed(body) = spec(body).keyed_criteria.map { |criterion| [criterion.key, criterion.text] }

  def test_a_bracketed_key_names_the_criterion
    assert_equal [["abandon-close", "The close works"]], keyed("## Done criteria\n- [ ] [abandon-close] The close works\n")
  end

  def test_a_criterion_without_a_key_uses_its_text_as_key
    assert_equal [["It ships", "It ships"]], keyed("## Done criteria\n- It ships\n")
  end

  def test_a_checkbox_is_not_a_key
    assert_equal [["x done", "x done"], ["[a] one", "[a] one"]], keyed("## Done criteria\n- [x] x done\n- [a] one\n")
  end

  def test_a_bare_key_is_its_own_text
    assert_equal [["[only-key]", "[only-key]"]], keyed("## Done criteria\n- [only-key]\n")
  end

  def test_done_criteria_keep_the_bracketed_key_in_their_text
    assert_equal ["[abandon-close] The close works"], spec("## Done criteria\n- [ ] [abandon-close] The close works\n").done_criteria
  end

  def test_a_bullet_reads_nil_for_a_line_that_is_not_one
    assert_equal ["Done", nil], [Spec.bullet("- [X] Done "), Spec.bullet("Done")]
  end

  def test_constraints_are_the_bullets_under_the_constraints_heading
    read = spec("## Constraints\n- No new gem\n- [ ] Keep it plain\n\n## Notes\n- Other\n")

    assert_equal ["No new gem", "Keep it plain"], read.constraints
  end

  def test_a_spec_without_constraints_has_none
    assert_empty spec("## Done criteria\n- It ships\n").constraints
  end
end

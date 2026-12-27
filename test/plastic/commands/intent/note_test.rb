# frozen_string_literal: true

require_relative "../../../test_helper"

class IntentNoteCaseTest < Plastic::TestCase
  def test_a_plain_note_prints_the_note_and_offers_next
    ran("intent new Alpha")

    assert_case line('intent note 1 "all checks pass"'), code: 0, out: ["note: all checks pass", "next: plastic next"]
  end

  def test_a_note_of_the_commit_kind_prints_the_commit_and_offers_next
    ran("intent new Alpha")

    assert_case line('intent note 1 "abc123 proves it" --kind Commit'), code: 0,
      out: ["commit: abc123 proves it", "next: plastic next"]
  end

  def test_a_merged_note_prints_the_line_and_offers_next
    ran("intent new Alpha")

    assert_case line(%(intent note 1 "plastic/1 into alpha at pull request 5" --kind Merged)), code: 0,
      out: ["merged: plastic/1 into alpha at pull request 5", "next: plastic next"]
  end

  def test_a_note_on_a_missing_intent_exits_1_and_names_it
    assert_case line('intent note 9 "text"'), code: 1, out: "", err: ["no intent 9 in this store"]
  end
end

class IntentNoteTest < Plastic::TestCase
  OUTCOME = "# Outcome\n\nDelivered.\n"
  FILE = "outcome.md"

  def call(*args) = plastic("intent", "note", *args, table: Plastic::CLI::TABLE)

  def body = retrieval.fetch("1", FILE).body

  def outcome_rows = store_graphs.databases.fetch(:store).rows("SELECT body FROM documents WHERE path = :path", path: FILE).map(&:values)

  def with_outcome(text = OUTCOME)
    intent = open_intent
    write("#{intent.dir}/#{FILE}", text)
    sync_up
    intent
  end

  def test_a_note_lands_under_a_notes_heading_and_keeps_the_text
    with_outcome

    result = call("1", "all checks pass")

    assert_equal 0, result.code, result.err
    assert_equal "#{OUTCOME}\n## Notes\n\n- Note: all checks pass\n", body
  end

  def test_a_note_of_the_report_kind_is_labeled_report
    with_outcome

    call("1", "the audit is in resources/output/reports/audit.md", "--kind", "report")

    assert_equal "#{OUTCOME}\n## Notes\n\n- Report: the audit is in resources/output/reports/audit.md\n", body
  end

  def test_a_second_note_goes_under_the_same_heading
    with_outcome

    call("1", "first")
    call("1", "second")

    assert_equal "#{OUTCOME}\n## Notes\n\n- Note: first\n- Note: second\n", body
  end

  def test_a_note_goes_at_the_end_of_an_existing_notes_section
    with_outcome("# Outcome\n\n## Notes\n\n- Review: earlier\n\n## Verification\n\n- Merged: yes\n")

    call("1", "later")

    assert_equal "# Outcome\n\n## Notes\n\n- Review: earlier\n- Note: later\n\n## Verification\n\n- Merged: yes\n", body
  end

  def test_the_kind_is_kept
    with_outcome

    call("1", "abc123 proves the rows", "--kind", "Commit")

    assert_includes body, "- Commit: abc123 proves the rows\n"
  end

  def test_an_unknown_kind_exits_2_and_writes_nothing
    with_outcome

    result = call("1", "text", "--kind", "Typo")

    assert_equal [2, OUTCOME, true], [result.code, body, result.err.include?("KIND takes Note, Review, Commit, Report, Merged, Committed, Delivered, Pull request, Approved, Reverted, Abandoned")]
  end

  def test_an_outcome_file_edited_by_hand_fails_the_note_and_writes_nothing
    intent = with_outcome
    write("#{intent.dir}/#{FILE}", "#{OUTCOME}\nEdited by hand.\n")
    before = outcome_rows
    result = call("1", "all checks pass")

    assert_equal [1, before, true], [result.code, outcome_rows, result.err.include?("run plastic store sync up first")]
  end

  def test_the_outcome_file_is_printed_from_the_rows
    intent = with_outcome

    call("1", "all checks pass")

    assert_equal body, File.read(store_path("#{intent.dir}/#{FILE}"))
  end

  def test_an_intent_with_no_outcome_gets_one_holding_the_note
    open_intent

    result = call("1", "first thought")

    assert_equal 0, result.code, result.err
    assert_equal "# Outcome\n\n## Notes\n\n- Note: first thought\n", body
  end

  def test_the_files_row_names_the_outcome_file
    intent = with_outcome

    result = call("1", "all checks pass", "--json")

    assert_includes JSON.parse(result.out).dig("result", "files"), "#{intent.dir}/#{FILE}"
  end

  %w[done abandoned].each do |status|
    define_method(:"test_a_#{status}_intent_fails_the_note_offers_next_and_writes_no_row") do
      open_intent(status:)
      before = outcome_rows

      result = call("1", "late thought")

      assert_equal [3, before], [result.code, outcome_rows]
      assert_includes result.err, "is #{status}"
      assert_match(/^next: plastic next/, result.out)
    end
  end

  def test_an_unknown_intent_fails_and_writes_nothing
    result = call("9", "text")

    assert_equal 1, result.code
    assert_empty(result.out.lines.grep(/^files:/))
  end
end

# The outcome a Verification note is written into, and the command that writes it.
module IntentNoteVerificationCase
  OUTCOME = "# Outcome\n\nDelivered.\n"

  def call(*args) = plastic("intent", "note", *args, table: Plastic::CLI::TABLE)

  def body = retrieval.fetch("1", "outcome.md")&.body

  def with_outcome(text = OUTCOME)
    intent = open_intent
    write("#{intent.dir}/outcome.md", text)
    sync_up
    intent
  end
end

class IntentNoteVerificationTest < Plastic::TestCase
  include IntentNoteVerificationCase

  MERGED = "plastic/1 into alpha at pull request 5 (merge commit abc1234)"

  def test_a_merged_note_lands_under_a_verification_heading
    with_outcome

    result = call("1", MERGED, "--kind", "Merged")

    assert_equal [0, ""], [result.code, result.err]
    assert_equal "#{OUTCOME}\n## Verification\n\n- Merged: #{MERGED}\n", body
  end

  def test_the_kind_is_matched_without_regard_to_case_and_written_as_its_label
    with_outcome

    call("1", MERGED, "--kind", "merged")

    assert_includes body, "- Merged: #{MERGED}\n"
  end

  def test_a_kind_of_two_words_is_written_under_verification
    with_outcome

    result = call("1", "https://example.test/pull/5", "--kind", "pull request")

    assert_equal [0, "#{OUTCOME}\n## Verification\n\n- Pull request: https://example.test/pull/5\n"], [result.code, body]
  end

  def test_a_verification_line_goes_into_the_verification_section_at_any_level
    with_outcome("# Outcome\n\nDelivered.\n\n### Verification\n\n- Pull request: 5\n\n## Notes\n\n- Report: r\n")

    call("1", MERGED, "--kind", "Merged")

    assert_equal "# Outcome\n\nDelivered.\n\n### Verification\n\n- Pull request: 5\n- Merged: #{MERGED}\n\n## Notes\n\n- Report: r\n", body
  end

  def test_a_merged_note_not_in_its_form_fails_names_the_form_and_writes_nothing
    with_outcome

    result = call("1", "pending", "--kind", "Merged")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Merged line takes the form '<branch> into <base> at <commit or pull request>'\n"], [result.out, result.err]
  end

  # Done criterion c3 of intent 546: a Merged note starts with its branch, so a note that names only the base fails.
  def test_a_merged_note_that_names_no_branch_fails_names_the_form_and_writes_nothing
    with_outcome

    results = ["main at abc1234", "main at pull request 5"].map { |text| call("1", text, "--kind", "Merged") }

    assert_equal [[1, ""]] * 2, results.map { |result| [result.code, result.out] }
    assert_equal ["plastic: the Merged line takes the form '<branch> into <base> at <commit or pull request>'\n"] * 2, results.map(&:err)
    assert_equal OUTCOME, body
  end

  def test_a_delivered_note_not_in_its_form_shows_the_text_without_its_label
    with_outcome

    result = call("1", "resume.pdf because it is a document", "--kind", "Delivered")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Delivered line takes the form 'resources/output/<path> because <reason>'\n"], [result.out, result.err]
  end

  def test_a_note_that_carries_its_own_label_fails_and_shows_the_text_without_it
    with_outcome

    result = call("1", "Merged: #{MERGED}", "--kind", "Merged")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Merged line takes the form '<branch> into <base> at <commit or pull request>'\n"], [result.out, result.err]
  end

  def test_an_approval_in_its_form_is_written
    with_outcome

    result = call("1", "the owner on 2026-11-24", "--kind", "Approved")

    assert_equal [0, true], [result.code, body.include?("- Approved: the owner on 2026-11-24\n")]
  end

  def test_an_approval_not_in_its_form_fails_and_names_the_form
    with_outcome

    result = call("1", "not yet", "--kind", "Approved")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Approved line takes the form '<person> on <YYYY-MM-DD>'\n"], [result.out, result.err]
  end

  def test_an_approval_that_carries_its_own_label_fails_and_shows_the_text_without_it
    with_outcome

    result = call("1", "Approved: the owner on 2026-12-12", "--kind", "Approved")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Approved line takes the form '<person> on <YYYY-MM-DD>'\n"], [result.out, result.err]
  end

  def test_a_commit_note_not_in_its_form_fails_and_names_the_form
    with_outcome

    result = call("1", "plastic/1 at the last commit", "--kind", "Committed")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Committed line takes the form '<branch> at <commit>'\n"], [result.out, result.err]
  end

  def test_an_abandon_reason_naming_the_superseding_intent_is_written
    with_outcome

    result = call("1", "superseded by intent 12", "--kind", "Abandoned")

    assert_equal [0, true], [result.code, body.include?("- Abandoned: superseded by intent 12\n")]
  end

  def test_an_abandon_reason_saying_why_it_was_dropped_is_written
    with_outcome

    assert_equal 0, call("1", "dropped because the owner chose another tool", "--kind", "Abandoned").code
  end

  def test_an_abandon_reason_in_neither_form_fails_and_names_both
    with_outcome

    result = call("1", "no longer needed", "--kind", "Abandoned")

    assert_equal [1, OUTCOME], [result.code, body]
    assert_equal ["", "plastic: the Abandoned line takes the form 'superseded by intent <id>' or 'dropped because <reason>'\n"], [result.out, result.err]
  end

  def test_a_reverted_line_takes_any_text
    with_outcome

    result = call("1", "nothing delivered", "--kind", "Reverted")

    assert_equal [0, true], [result.code, body.include?("- Reverted: nothing delivered\n")]
  end
end

class IntentNoteReviewStopTest < Plastic::TestCase
  include LifecycleHelper

  MERGED = "plastic/1 into main at abc1234"
  STOP = "because: the outcome holds the note, and intent 1 waits on the owner because the review rounds of intent 1 are used; the owner decides between " \
    "closing the intent as done with plastic intent end 1 REASON --owner, abandoning it with plastic intent abandon 1, a follow-up intent with " \
    "plastic intent handover 1 FOLLOW_UP REASON --owner, and one more round with plastic intent grant 1 REASON --owner"

  def setup
    super
    specified(records: "")
    delivered_nodes
  end

  def merged = cli("intent", "note", "1", MERGED, "--kind", "Merged")

  def test_a_delivery_note_on_an_intent_stopped_for_the_owner_names_the_stop_and_its_commands
    rounds_used
    result = merged

    assert_call result, code: 0, out: [STOP], err: ""
    refute_match(/^next:/, result.out)
  end

  def test_the_delivery_note_on_a_stopped_intent_is_written
    rounds_used
    merged

    assert_includes retrieval.fetch("1", "outcome.md").body, "- Merged: #{MERGED}\n"
  end

  def test_a_delivery_note_with_a_round_left_offers_next
    cli("intent", "verdict", "1", "revise", "one")
    cli("intent", "verdict", "1", "revise", "two")

    assert_call merged, code: 0, out: ["next: plastic next", "because: the outcome holds the note"], err: ""
  end

  def test_a_delivery_note_after_a_handover_offers_next
    rounds_used
    open_intent("Follow up")
    cli("intent", "handover", "1", "2", "Intent 2 carries the gap", "--owner")

    assert_match(/^next: plastic next/, merged.out)
  end
end

# A Verification note read as outcome.md reads it: a text that opens with its label word, in asterisks or not, and a
# text with a line break fail and write nothing.
class IntentNoteReadBackTest < Plastic::TestCase
  include IntentNoteVerificationCase

  def test_an_approval_that_opens_with_its_label_word_in_any_other_way_fails_and_leaves_the_outcome
    with_outcome

    results = ["Approved by the owner on 2026-12-12", "Approved\t: the owner on 2026-12-12", "Approved - the owner on 2026-12-12"].map do |text|
      call("1", text, "--kind", "Approved")
    end

    assert_equal [[1, "", "plastic: the Approved line takes the form '<person> on <YYYY-MM-DD>'\n"]] * 3, results.map { |result| [result.code, result.out, result.err] }
    assert_equal OUTCOME, body
  end

  def test_a_label_word_in_asterisks_fails_as_outcome_md_would_read_it_and_leaves_the_outcome
    with_outcome
    texts = { "Approved" => "**Approved** by the owner on 2026-12-12", "Merged" => "**Merged** into main at 4f2a9c1",
              "Committed" => "**Committed** at 4f2a9c1" }

    results = [*texts, %w[Approved **Approved:**\ the\ owner\ on\ 2026-12-12]].map { |kind, text| call("1", text, "--kind", kind) }

    assert_equal [[1, ""]] * 4, results.map { |result| [result.code, result.out] }
    assert_equal ["Approved", "Merged", "Committed", "Approved"], results.map { |result| result.err[/the (\w+) line takes the form/, 1] }
    assert_equal OUTCOME, body
  end

  def test_a_label_word_with_a_dash_right_after_it_fails_and_leaves_the_outcome
    with_outcome
    texts = dashed_texts

    results = texts.map { |kind, text| call("1", text, "--kind", kind) }

    assert_equal texts.map { |kind, _| [1, "", kind] }, results.map { |result| [result.code, result.out, result.err[/the (\w+) line takes the form/, 1]] }
    assert_equal OUTCOME, body
  end

  def test_an_approval_with_asterisks_that_is_written_is_also_counted
    with_outcome

    result = call("1", "**the owner** on 2026-12-12", "--kind", "Approved")

    assert_equal [0, true], [result.code, Plastic::Graph::Knowledge::Outcome.new(retrieval, "1").approved?]
  end

  def test_a_note_with_a_carriage_return_fails_and_leaves_the_outcome
    with_outcome

    result = call("1", "Approved\r: the owner on 2026-12-12", "--kind", "Approved")

    assert_equal [1, "", "plastic: the note is one line; it holds a line break\n", OUTCOME], [result.code, result.out, result.err, body]
  end

  def test_a_label_word_in_marks_after_a_comma_or_after_a_unicode_space_fails_and_leaves_the_outcome
    with_outcome
    texts = ["_Approved_ by the owner on 2026-12-12", "`Approved` by the owner on 2026-12-12", "\"Approved\" by the owner on 2026-12-12",
      "Approved, by the owner on 2026-12-12", "Approved.—the owner on 2026-12-12", " Approved by the owner on 2026-12-12",
      " Approved by the owner on 2026-12-12", "　Approved by the owner on 2026-12-12"]

    results = texts.map { |text| call("1", text, "--kind", "Approved") }

    assert_equal [[1, "", "plastic: the Approved line takes the form '<person> on <YYYY-MM-DD>'\n"]] * 8, results.map { |result| [result.code, result.out, result.err] }
    assert_equal OUTCOME, body
  end

  def test_a_name_that_only_starts_with_the_label_word_is_written
    with_outcome

    result = call("1", "merged-fix into main at 4f2a9c1", "--kind", "Merged")

    assert_equal [0, true], [result.code, body.include?("- Merged: merged-fix into main at 4f2a9c1\n")]
  end

  private

  # The label word with a hyphen, an en dash or an em dash right after it, then the rest of a text in form, and
  # one with an em dash and nothing more.
  def dashed_texts
    rests = { "Approved" => " the owner on 2026-12-12", "Merged" => " into main at 4f2a9c1", "Committed" => " at 4f2a9c1" }
    rests.to_a.product(%w[- – —]).map { |(kind, rest), dash| [kind, "#{kind}#{dash}#{rest}"] } << %w[Merged Merged—]
  end
end

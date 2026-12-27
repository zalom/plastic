# frozen_string_literal: true

require_relative "../../../test_helper"

module OutcomeHelpers
  def setup
    super
    @intent = open_intent
  end

  def read_outcome = Plastic::Graph::Knowledge::Outcome.new(retrieval, "1", folder:)

  def outcome(body)
    write("#{@intent.dir}/outcome.md", body)
    sync_up
    read_outcome
  end

  def records(body)
    read = outcome(body)
    read.merged?
  end

  def merged_value?(value) = outcome("## Verification\n- Merged: #{value}\n").merged?

  def approved_value?(value) = outcome("## Verification\n- Approved: #{value}\n").approved?
end

class KnowledgeOutcomeTest < Plastic::TestCase
  include OutcomeHelpers

  def test_the_merge_label_under_verification_counts
    assert records("# Outcome\n\n## Verification\n- Merged: branch into alpha at abc1\n")
  end

  def test_a_merge_line_outside_verification_does_not_count
    refute records("# Outcome\n\n- Merged: branch into alpha at abc\n\n## Verification\n- Tests pass\n\n## Notes\n- Merged: branch into alpha at abc\n")
  end

  def test_a_label_with_no_text_does_not_count
    refute records("## Verification\n- Merged:\n")
  end

  def test_labels_match_with_a_checkbox_and_any_case
    assert records("## Verification\n- [x] merged: branch into alpha at abc1\n")
  end

  def test_no_outcome_records_neither
    read = read_outcome

    refute_predicate read, :merged?
  end

  def test_a_bold_label_counts
    assert records("## Verification\n- **Merged:** branch into alpha at abc1\n")
  end

  def test_a_star_bullet_counts
    assert records("## Verification\n* Merged: branch into alpha at abc1\n")
  end

  def test_bullets_under_a_subheading_of_verification_count
    assert records("## Verification\n### Merge\n- Merged: branch into alpha at abc1\n### Map\n- other\n")
  end

  def test_a_third_level_verification_heading_counts
    assert records("### Verification\n- Merged: branch into alpha at abc1\n#### Detail\n- other\n## Next\n- Merged: branch into alpha at abc1\n")
  end

  def test_pull_request_approval_and_revert_bullets_are_read
    read = outcome("# Outcome\n\n## Verification\n- Pull request: https://example.test/pull/1\n- Approved: the owner on 2026-10-09\n- Reverted: nothing delivered\n")

    assert_equal [true, true, true], [read.pull_request?, read.approved?, read.reverted?]
  end
end

class KnowledgeOutcomeValuesTest < Plastic::TestCase
  include OutcomeHelpers

  NOT_MERGED = [
    "<branch> into <base> at <commit or pull request>", "not yet", "Not merged", "no", "No, the pull request is open", "awaiting review", "open",
    "waiting for CI", "unmerged", "never", "?", "\u2014", "0", "n.a.", "TODO", "false", "[ ] not merged", "`no`", "**no**", "\"no\"", "(pending)",
    "No-op change merged into alpha at abc", "N/A, merged by the owner at abc", "none needed, the change is docs only, pushed to alpha at abc",
    "Nothing to merge; the branch was empty", "yes", "x into alpha at TBD", "x into alpha at ?", "alpha at pending", "-"
  ].freeze

  MERGED = ["plastic/446--batch-3 into alpha at 2888a334", "branch into alpha at PR 9", "alpha at abc123", "x into main at pull request 58",
    "plastic/1 into alpha at abc123, then rebased"].freeze

  NOT_APPROVED = ["waiting for the owner", "requested", "no", "none", "pending", "not yet", "No objection from the owner",
    "<person> on <YYYY-MM-DD>", "by <person> on <date>", "by the owner on tomorrow"].freeze

  APPROVED = ["by the owner on 2026-11-14", "the owner on 2026-10-05", "Zed on 2026-10-05 in the pull request"].freeze

  def test_only_a_value_in_the_printed_form_of_merged_is_a_merge
    assert_equal [[], []], [NOT_MERGED.select { |value| merged_value?(value) }, MERGED.reject { |value| merged_value?(value) }]
  end

  def test_only_a_value_in_the_printed_form_of_approved_is_an_approval
    assert_equal [[], []], [NOT_APPROVED.select { |value| approved_value?(value) }, APPROVED.reject { |value| approved_value?(value) }]
  end

  NEGATIVE_APPROVED = ["no, changes requested on 2026-11-14", "pending review on 2026-11-20", "not yet, review due on 2026-11-20", "none on 2026-11-14",
    "rejected by Mira on 2026-11-14", "awaiting review on 2026-11-14", "changes requested on 2026-11-14", "declined on 2026-11-14",
    "denied by the owner on 2026-11-14", "requested on 2026-11-14"].freeze

  NEGATIVE_MERGED = ["pending at PR #57", "TBD at 2026-11-20", "not into alpha at 1"].freeze

  def test_an_approved_line_whose_first_word_is_negative_does_not_count
    assert_empty NEGATIVE_APPROVED.select { |value| approved_value?(value) }
  end

  def test_a_merged_line_whose_first_word_is_negative_does_not_count
    assert_empty NEGATIVE_MERGED.select { |value| merged_value?(value) }
  end

  MARKED_NEGATIVE = ["`no` on 2026-11-14", "\"no\", changes requested on 2026-11-14", "(pending) review on 2026-11-20", "[pending] on 2026-11-20",
    "_not_ yet, review due on 2026-11-20", "~~rejected~~ on 2026-11-14", "'none' on 2026-11-14"].freeze

  def test_a_negative_first_word_inside_marks_does_not_count
    assert_equal [[], false], [MARKED_NEGATIVE.select { |value| approved_value?(value) }, merged_value?("`pending` at PR #57")]
  end

  WIDER_MARKED_NEGATIVE = ["<pending> on 2026-11-20", "<not yet> on 2026-11-20", "( pending ) on 2026-11-20", "— pending on 2026-11-20",
    "> no, review on 2026-11-20", "\\[no\\] on 2026-11-20", "- pending on 2026-11-20"].freeze

  def test_a_negative_first_word_behind_angle_brackets_a_backslash_a_dash_or_spaces_does_not_count
    assert_equal [[], false, false], [WIDER_MARKED_NEGATIVE.select { |value| approved_value?(value) }, merged_value?("<pending> at PR #57"),
      merged_value?("`` pending `` at PR #57")]
  end

  def test_a_first_word_with_a_hyphen_inside_counts_since_a_branch_or_a_person_can_be_named_so
    assert_equal [true, true, true], [approved_value?("not-yet on 2026-11-20"), approved_value?("no-go on 2026-11-20"), merged_value?("not-yet at PR #57")]
  end

  def test_angle_brackets_count_unless_they_hold_a_placeholder_of_the_printed_form
    values = ["Mira Testa <mira@example.com> on 2026-11-14", "<person> on 2026-11-14", "Mira on <YYYY-MM-DD>"]

    assert_equal [true, false, false], values.map { |value| approved_value?(value) }
  end

  def test_the_last_part_of_a_merged_line_holds_a_digit_or_is_seven_to_forty_hex_characters
    counted = ["plastic/1 into alpha at deadbee", "plastic/1 into alpha at `deadbee`", "plastic/1 into alpha at https://github.com/example/repo/commit/abc1234"]
    refused = ["plastic/1 into alpha at deadbe", "plastic/1 into alpha at deadbeefoo", "plastic/1 into alpha at <sha>"]

    assert_equal [[true] * 3, [false] * 3], [counted, refused].map { |values| values.map { |value| merged_value?(value) } }
  end
end

class KnowledgeOutcomeMessagesTest < Plastic::TestCase
  include OutcomeHelpers

  def test_more_than_one_space_between_the_parts_of_a_merged_line_counts
    assert merged_value?("plastic/x  into alpha at 3f2a1b9")
  end

  def test_a_branch_of_more_than_one_word_is_refused_and_the_refusal_shows_the_form
    refused = ["PR #57 into alpha at 3f2a1b9", "pull request #57 into alpha at 3f2a1b9", "plastic/x into alpha via PR #57 at 3f2a1b9"]
    read = outcome("## Verification\n- Merged: #{refused.first}\n")

    assert_equal [[false] * 3, true], [refused.map { |value| merged_value?(value) }, read.missing_records.first.include?("'<branch> into <base> at <commit or pull request>' --kind Merged")]
  end

  def test_a_stored_line_that_opens_with_its_label_word_in_marks_or_after_a_comma_or_a_unicode_space_does_not_count
    values = ["_Approved_ by the owner on 2026-12-12", "Approved, by the owner on 2026-12-12", " Approved by the owner on 2026-12-12"]

    assert_equal [false] * 3, values.map { |value| approved_value?(value) }
  end

  def test_a_stored_line_with_a_name_that_only_starts_with_its_label_word_counts
    assert_equal [true, true], [merged_value?("merged-fix into main at 4f2a9c1"), approved_value?("Merged code paths on 2026-12-12")]
  end

  def test_an_approved_date_followed_by_a_time_counts
    assert approved_value?("the owner on 2026-11-14T10:00Z")
  end

  def test_the_label_of_approved_needs_its_colon_directly
    refute_predicate outcome("## Verification\n- Approved by: the owner on 2026-11-14\n"), :approved?
  end

  def test_a_negative_word_in_the_pull_request_label_still_counts_as_recorded
    read = outcome("## Verification\n- Pull request: no link yet\n")

    assert_predicate read, :pull_request?
  end

  def test_the_missing_record_message_quotes_the_value_and_shows_the_form_to_write
    message = outcome("## Verification\n- Merged: N/A, merged by the owner at abc\n").missing_records.first

    assert_includes message, "Merged: N/A, merged by the owner at abc"
    assert_includes message, "'<branch> into <base> at <commit or pull request>' --kind Merged"
  end

  def test_a_value_out_of_form_is_named_with_its_label_and_a_value_in_form_or_an_absent_one_is_not
    read = outcome("## Verification\n- Approved: none\n- Merged: plastic/1 into alpha at abc123\n")

    assert_equal ["Approved: none", nil, nil], [read.rejected("Approved"), read.rejected("Merged"), read.rejected("Pull request")]
  end

  def test_the_missing_record_message_asks_for_one_of_the_three_delivery_lines_when_none_is_there
    message = outcome("## Verification\n- Tests pass\n").missing_records.first

    ["'<branch> into <base> at <commit or pull request>' --kind Merged", "'<branch> at <commit>' --kind Committed",
      "'resources/output/<path> because <reason>' --kind Delivered", "plastic intent note 1"].each { |part| assert_includes message, part }
  end

  def test_missing_pull_request_approval_and_revert_bullets_read_false
    read = outcome("# Outcome\n\n## Verification\n- Merged: into alpha\n")

    assert_equal [false, false, false], [read.pull_request?, read.approved?, read.reverted?]
  end
end

class KnowledgeOutcomeDeliveryTest < Plastic::TestCase
  include OutcomeHelpers

  RESUME = "resources/output/files/resume.pdf"

  def delivered_file = write("#{@intent.dir}/#{RESUME}", "%PDF")

  def delivered_line = "- Delivered: #{RESUME} because the resume lives outside version control\n"

  def test_a_direct_commit_is_a_delivery_record_and_not_a_merge
    read = outcome("## Verification\n- Committed: main at 4f2a9c1\n")

    assert_equal [true, true, false], [read.delivery_recorded?, read.committed?, read.merged?]
  end

  def test_delivered_files_that_exist_in_the_intent_folder_are_a_delivery_record
    delivered_file

    assert_predicate outcome("## Verification\n#{delivered_line}"), :delivery_recorded?
  end

  def test_delivered_files_that_are_not_in_the_intent_folder_are_refused_and_named
    read = outcome("## Verification\n#{delivered_line}")

    assert_equal [false, true], [read.delivery_recorded?, read.missing_records.first.include?(RESUME)]
  end

  def test_a_path_that_climbs_out_of_its_folder_is_refused_even_when_the_file_exists
    delivered_file

    refute_predicate outcome("## Verification\n- Delivered: resources/output/../output/files/resume.pdf because x\n"), :delivery_recorded?
  end

  def test_a_delivery_line_that_starts_with_a_denying_word_is_refused
    delivered_file
    lines = ["Committed: not yet at 4f2a9c1", "Delivered: n/a #{RESUME} because x", "Committed: pending at 4f2a9c1"]

    assert_empty(lines.select { |line| outcome("## Verification\n- #{line}\n").delivery_recorded? })
  end

  def test_a_merge_or_a_commit_alone_leaves_no_record_missing
    lines = ["Merged: plastic/1 into alpha at abc1234", "Committed: main at 4f2a9c1"]

    assert_equal [[], []], lines.map { |line| outcome("## Verification\n- #{line}\n").missing_records }
  end

  def test_delivered_files_alone_leave_no_record_missing
    delivered_file

    assert_empty outcome("## Verification\n#{delivered_line}").missing_records
  end

  def test_an_old_architecture_map_line_is_ignored_and_its_absence_is_not_asked_for
    with_line = outcome("## Verification\n- Merged: plastic/1 into alpha at abc1234\n- Architecture map: enola at abc1234\n")
    without_line = outcome("## Verification\n- Merged: plastic/1 into alpha at abc1234\n")

    assert_equal [[], []], [with_line.missing_records, without_line.missing_records]
  end

  def test_the_outcome_no_longer_answers_for_an_architecture_map
    refute_respond_to read_outcome, :map_recorded?
    refute_respond_to read_outcome, :architecture_map?
  end

  def test_a_rejected_delivery_line_is_named_with_the_form_of_its_label
    read = outcome("## Verification\n- Committed: main at PR 57\n")

    assert_equal ["Committed: main at PR 57", true], [read.delivery_rejection, read.missing_records.first.include?("'<branch> at <commit>' --kind Committed")]
  end

  def test_a_bullet_wrapped_over_indented_lines_reads_whole
    read = outcome("## Verification\n- Merged: branch into alpha at pull request 190\n  (merge commit abc1)\n- Tests: green\n")

    assert_equal ["branch into alpha at pull request 190 (merge commit abc1)"], read.values("Merged")
  end

  def test_an_indented_sub_bullet_is_not_joined_onto_the_bullet_above
    read = outcome("## Verification\n- Tests: green\n  - Merged: branch into alpha at abc1\n")

    assert_equal ["green"], read.values("Tests")
    assert_empty read.values("Merged")
  end
end

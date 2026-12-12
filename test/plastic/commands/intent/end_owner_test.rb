# frozen_string_literal: true

require_relative "../../../test_helper"

# The owner's close: intent end with a reason and --owner closes an intent whose review rounds are used.
module EndOwnerFixture
  REASON = "The last gap is fixed and merged"
  LINE = "Closed by the owner: #{REASON}"
  ROUND_LEFT = "intent 1 still has a review round left or holds an accepted review; the owner's close needs the rounds used"

  def closed_by_owner_lines = work_rows("work_log").select { |row| row.fetch("kind") == "closed_by_owner" }.map { |row| row.fetch("text") }

  def owner_close(*args) = cli("intent", "end", "1", *args)

  def status = retrieval.intent("1").status

  def completion = work_rows("completions").first
end

class IntentEndOwnerTest < Plastic::TestCase
  include LifecycleHelper
  include EndOwnerFixture

  def setup
    super
    specified
    delivered_nodes
    review_off
  end

  def test_after_the_third_revise_the_owner_close_ends_the_intent_as_delivered
    rounds_used
    result = owner_close(REASON, "--owner")
    row = store_graphs.databases.fetch(:store).rows("SELECT status, disposition FROM intents WHERE intent_id = '1'").first

    assert_call result, code: 0, out: ["intent: 1 done"], err: ""
    assert_equal({ "status" => "done", "disposition" => "delivered" }, row)
  end

  def test_the_owner_close_writes_one_closed_by_owner_line_with_the_reason
    rounds_used
    owner_close(REASON, "--owner")

    assert_equal [LINE], closed_by_owner_lines
    assert_includes File.read(store_path("store/1--alpha/work.log")), LINE
  end

  def test_the_owner_close_of_an_intent_in_a_repository_hands_over_the_removal_of_its_worktree_and_of_its_merged_branch
    rounds_used
    repo = register_repo
    worktree = File.join(repo, ".claude", "worktrees", "1--alpha")

    assert_call owner_close(REASON, "--owner"), code: 0, err: "", out: ["1. Stop the processes and the agents that intent 1 started",
      "2. Remove the worktree of intent 1 at #{worktree} from the repository at #{repo}.",
      "3. Delete the branch plastic/1--alpha of the repository at #{repo} once it is merged."]
  end

  def test_the_completion_row_of_the_owner_close_names_the_owner_as_its_judge
    rounds_used
    owner_close(REASON, "--owner")

    assert_equal "owner", completion.fetch("judge")
  end

  def test_the_owner_close_writes_no_verdict_no_grant_and_no_handover
    rounds_used
    owner_close(REASON, "--owner")
    kinds = work_rows("work_log").map { |row| row.fetch("kind") }

    assert_equal [3, [], nil], [work_rows("verdicts").size, kinds & %w[granted handed_over abandoned], retrieval.intent("2")]
  end

  def test_a_reason_without_owner_exits_2_and_writes_nothing
    rounds_used
    result = owner_close(REASON)

    assert_call result, code: 2, out: "", err: ["--owner"]
    assert_equal ["in_progress", []], [status, closed_by_owner_lines]
  end

  def test_owner_without_a_reason_exits_2_and_writes_nothing
    rounds_used
    result = owner_close("--owner")

    assert_call result, code: 2, out: "", err: ["REASON"]
    assert_equal ["in_progress", []], [status, closed_by_owner_lines]
  end

  def test_with_a_round_left_the_owner_close_exits_3_and_writes_nothing
    cli("intent", "verdict", "1", "revise", "one")
    cli("intent", "verdict", "1", "revise", "two")
    result = owner_close(REASON, "--owner")

    assert_call result, code: 3, out: "", err: [ROUND_LEFT, OWNER_LINE.chomp]
    assert_equal ["in_progress", []], [status, closed_by_owner_lines]
  end

  def test_with_a_counting_accept_the_owner_close_exits_3_and_writes_nothing
    set_node_times(EARLY)
    put_verdict(1, "accept", LATE)
    result = owner_close(REASON, "--owner")

    assert_call result, code: 3, out: "", err: [ROUND_LEFT, OWNER_LINE.chomp]
    assert_equal ["in_progress", []], [status, closed_by_owner_lines]
  end

  def test_an_earlier_owner_ruling_does_not_close_the_intent
    cli("intent", "rule", "1", "Consider the work done")
    rounds_used
    result = owner_close

    assert_equal [3, "in_progress", []], [result.code, status, closed_by_owner_lines]
  end
end

class IntentEndOwnerChecksTest < Plastic::TestCase
  include LifecycleHelper
  include EndOwnerFixture

  def test_the_owner_close_still_stops_on_a_missing_delivery
    specified(records: "")
    delivered_nodes
    review_off
    rounds_used
    result = owner_close(REASON, "--owner")

    assert_call result, code: 1, out: ["Record the delivery of intent 1"], err: ""
    assert_equal ["in_progress", [], nil], [status, closed_by_owner_lines, completion]
  end

  def test_the_owner_close_still_stops_on_a_live_node
    specified
    delivered_nodes
    review_off
    cli("node", "add", "1", "Extra", "--criterion", KEY)
    rounds_used
    result = owner_close(REASON, "--owner")

    assert_equal [1, "in_progress", [], nil], [result.code, status, closed_by_owner_lines, completion]
  end

  def test_the_refusal_of_a_used_round_names_the_owner_close_beside_abandon_handover_and_grant
    specified
    delivered_nodes
    review_off
    rounds_used
    result = owner_close

    assert_call result, code: 3, out: "", err: ["the review rounds of intent 1 are used; the owner decides between closing the intent as done with " \
      "plastic intent end 1 REASON --owner, abandoning it with plastic intent abandon 1, a follow-up intent with plastic intent handover 1 FOLLOW_UP " \
      "REASON --owner, and one more round with plastic intent grant 1 REASON --owner", OWNER_LINE.chomp]
  end
end

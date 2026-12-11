# frozen_string_literal: true

require_relative "../../../test_helper"

class IntentJudgeTest < Plastic::TestCase
  include LifecycleHelper

  def verdicts = work_rows("verdicts").sort_by { |row| row.fetch("round") }

  def judge(*args) = cli("intent", "judge", "1", *args)

  def setup
    super
    specified
    delivered_nodes
  end

  def test_a_call_writes_no_row_and_names_the_verdict_command
    result = judge

    assert_equal [0, []], [result.code, verdicts]
    assert_includes result.out, "plastic intent verdict 1 accept|revise TEXT"
  end

  def test_a_call_names_no_kind_of_judge
    out = judge.out.downcase

    %w[tests jev].each { |kind| refute_includes out, kind }
  end

  def test_an_option_exits_2
    result = judge("--verdict", "accept")

    assert_equal [2, []], [result.code, verdicts]
    assert_includes result.err, "invalid option: --verdict"
  end

  def test_a_call_after_two_verdicts_exits_3
    cli("intent", "verdict", "1", "revise", "one")
    cli("intent", "verdict", "1", "revise", "two")

    assert_equal 3, judge.code
  end

  def test_a_call_after_an_accept_says_accepted_and_offers_the_end
    cli("intent", "verdict", "1", "accept", "fine")
    result = judge

    assert_equal 0, result.code
    assert_includes result.out, "accepted"
    assert_match(/^next: plastic intent end 1/, result.out)
  end

  def test_an_accept_older_than_a_node_prints_the_judge_steps_again
    put_verdict(1, "accept", EARLY)
    set_node_times(LATE)
    result = judge

    assert_equal 0, result.code
    assert_includes result.out, "plastic intent verdict 1 accept|revise TEXT"
  end

  def test_a_revise_then_a_stale_accept_exits_3_with_the_round_used
    put_verdict(1, "revise", EARLY)
    put_verdict(2, "accept", MIDDLE)
    set_node_times(LATE)
    result = judge

    assert_equal [3, true], [result.code, result.err.end_with?(OWNER_LINE)]
    assert_includes result.err, "the judge's review round of intent 1 is used; the owner decides between abandoning the intent with plastic intent abandon 1, a follow-up intent with plastic intent handover 1 FOLLOW_UP REASON --owner, and one more round with plastic intent grant 1 REASON --owner"
    assert_includes result.err, "abandoning the intent"
  end

  def test_a_third_verdict_after_a_revise_and_a_stale_accept_exits_3_with_two_rows
    put_verdict(1, "revise", EARLY)
    put_verdict(2, "accept", MIDDLE)
    set_node_times(LATE)
    result = cli("intent", "verdict", "1", "accept", "again")

    assert_equal [3, 2], [result.code, verdicts.size]
  end

  def test_two_judge_calls_write_no_row
    judge
    judge

    assert_equal [], verdicts
  end
end

class IntentJudgeRefusalTest < Plastic::TestCase
  include LifecycleHelper

  def test_a_missing_intent_fails
    result = cli("intent", "judge", "9")

    assert_equal [1, ""], [result.code, result.out]
    assert_includes result.err, "no intent 9 in this store"
  end

  %w[done abandoned].each do |status|
    define_method(:"test_a_#{status}_intent_fails") do
      open_intent(status:)

      assert_equal 3, cli("intent", "judge", "1").code
    end
  end
end

class IntentJudgeUncoveredCriterionTest < Plastic::TestCase
  include LifecycleHelper

  TWO = { KEY => CRITERION, "extra" => "Also works" }.freeze

  def setup
    super
    specified(TWO)
    delivered_nodes({ KEY => CRITERION })
  end

  def verdicts = work_rows("verdicts")

  def test_a_criterion_with_no_done_node_exits_3_and_names_it
    result = cli("intent", "judge", "1")

    assert_equal 3, result.code
    assert_includes result.err, "extra"
    refute_includes result.err, "[#{KEY}]"
  end

  def test_a_criterion_with_no_done_node_gives_the_step_to_the_agent_with_the_node_to_add
    result = cli("intent", "judge", "1")

    assert_equal [3, true, true], [result.code, result.err.end_with?("\nThis step belongs to the agent. Do what the refusal asks, or run the next: line; do not retry with a flag.\n"), result.out.include?("next: plastic node add 1 TITLE --criterion KEY\n")]
  end

  def test_the_refusal_names_the_repair
    err = cli("intent", "judge", "1").err

    assert_includes err, "plastic node add 1 TITLE --criterion KEY"
  end

  def test_a_node_added_but_not_done_still_leaves_the_criterion_uncovered
    cli("node", "add", "1", "Deliver extra", "--criterion", "extra")

    assert_equal 3, cli("intent", "judge", "1").code
  end

  def test_a_done_node_for_the_criterion_lets_the_judge_run
    cli("node", "add", "1", "Deliver extra", "--criterion", "extra")
    cli("node", "claim", "1", "n2", "--agent", "plastic-executor")
    cli("node", "done", "1", "n2", "Acceptance passes for extra")

    assert_equal 0, cli("intent", "judge", "1").code
  end

  def test_an_accept_verdict_exits_3_and_writes_no_row
    result = cli("intent", "verdict", "1", "accept", "fine")

    assert_equal [3, []], [result.code, verdicts]
    assert_includes result.err, "extra"
  end

  def test_a_revise_verdict_is_still_recorded
    assert_equal [0, 1], [cli("intent", "verdict", "1", "revise", "extra is missing").code, verdicts.size]
  end
end

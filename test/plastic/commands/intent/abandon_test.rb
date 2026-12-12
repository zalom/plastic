# frozen_string_literal: true

require_relative "../../../test_helper"

class IntentAbandonCaseTest < Plastic::TestCase
  OUTCOME = "# Outcome\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n- Reverted: nothing delivered\n"

  def abandoned
    ran("intent new Alpha")
    write("store/1--alpha/outcome.md", OUTCOME)
    sync_up
  end

  def test_abandoning_prints_the_status_and_the_stop_step_for_the_processes
    abandoned

    assert_case line("intent abandon 1"), code: 0, out: ["intent: 1 abandoned",
      "1. Stop the processes and the agents that intent 1 started: servers, watchers, background jobs and subagents. " \
      "Plastic runs none of them and stops none of them."]
  end

  def test_abandoning_an_abandoned_intent_exits_3_and_says_it_cannot
    abandoned
    ran("intent abandon 1")

    assert_case line("intent abandon 1"), code: 3, out: "", err: ["intent 1 is abandoned; it can no longer be abandoned"]
  end

  def test_abandoning_a_missing_intent_exits_1_and_names_it
    assert_case line("intent abandon 9"), code: 1, out: "", err: ["no intent 9 in this store"]
  end
end

# An intent to abandon, with the outcome lines it is given.
module IntentAbandonFixture
  REASON = "- Abandoned: dropped because the need went away\n"
  REVERTED = "- Reverted: nothing delivered\n"

  def droppable(reverted: true, reason: REASON, **fields)
    intent = open_intent("Alpha", **fields)
    write("#{intent.dir}/outcome.md", "# Outcome\n\nDropped: the need went away.\n\n## Verification\n#{reason}#{REVERTED if reverted}")
    cli("store", "sync", "up")
    intent
  end

  def abandon(*extra) = cli("intent", "abandon", "1", *extra)

  def supersede(from, to)
    store_graphs.databases.fetch(:store).transaction do |batch|
      batch.put(:links, { from_ref: from, to_ref: to, kind: "supersedes", at: Plastic::TestCase::LifecycleHelper::EARLY })
    end
  end
end

class IntentAbandonTest < Plastic::TestCase
  include LifecycleHelper
  include IntentAbandonFixture

  def test_an_option_is_a_usage_error
    droppable

    result = abandon("--judge", "agent")

    assert_equal [2, "open"], [result.code, retrieval.intent("1").status]
    assert_includes result.err, "invalid option: --judge"
  end

  def test_a_started_intent_without_the_reverted_bullet_hands_over_the_revert_steps
    droppable(reverted: false, status: "in_progress")
    result = abandon

    assert_equal [0, "in_progress"], [result.code, retrieval.intent("1").status]
    assert_includes result.out, "--kind Reverted"
  end

  def test_an_open_intent_with_a_node_without_the_reverted_bullet_hands_over_the_revert_steps
    droppable(reverted: false)
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    result = abandon

    assert_equal [0, "open"], [result.code, retrieval.intent("1").status]
    assert_includes result.out, "--kind Reverted"
  end

  %w[future open].each do |status|
    define_method(:"test_an_unstarted_#{status}_intent_with_no_node_closes_with_no_reverted_bullet") do
      droppable(reverted: false, status:)
      result = abandon

      assert_equal [0, "", "abandoned"], [result.code, result.err, retrieval.intent("1").status]
      assert_includes result.out, "intent: 1 abandoned"
    end
  end

  def test_the_revert_step_tells_the_agent_to_use_version_control_as_the_project_defines_it
    droppable(reverted: false, status: "in_progress")
    result = abandon

    refute_includes result.out, "your own"
    assert_call result, code: 0, out: [
      "Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, or as the project's history shows when neither does: undo what intent 1 changed and revert any commit that reached the base.",
      "Plastic runs no version control command; it records what you write.",
      "Write why the intent is dropped with plastic intent outcome 1 --from FILE.",
      "Record the reason with plastic intent note 1 'superseded by intent <id>' --kind Abandoned, or plastic intent note 1 'dropped because <reason>' --kind Abandoned, " \
      "and the revert with plastic intent note 1 '<what was undone, or nothing delivered>' --kind Reverted. Then run plastic intent abandon 1 again."
    ]
  end

  def test_with_the_reverted_bullet_it_closes_cancelled_with_no_completion
    droppable
    result = abandon

    assert_equal 0, result.code
    assert_equal ["abandoned", "cancelled", nil], [retrieval.intent("1").status, retrieval.intent("1").disposition, structure.completions("1").first]
  end

  def test_abandoning_prints_the_index_and_the_work_log_line_it_wrote
    droppable
    result = abandon

    assert_call result, code: 0, out: /^files:  store\/index\.json\n        store\/1--alpha\/work\.log\n/
    assert_includes File.read(store_path("store/1--alpha/work.log")), "abandoned - - Abandoned: cancelled"
  end

  def test_a_sync_down_after_an_abandon_writes_no_file
    droppable
    abandon

    assert_call cli("store", "sync", "down"), code: 0, out: "next: plastic next\nbecause: the files hold every row that changed\n"
  end

  def test_an_outcome_changed_by_hand_and_not_read_in_refuses_and_names_sync_up
    droppable
    write("store/1--alpha/outcome.md", "#{File.read(store_path("store/1--alpha/outcome.md"))}\nA late line.\n")
    result = abandon

    assert_call result, code: 1, out: /\Anext: plastic store sync up\n/, err: /outcome.md/
    assert_equal "open", retrieval.intent("1").status
  end

  def test_a_supersedes_link_from_another_intent_gives_superseded
    droppable
    open_intent("Beta")
    supersede("2", "1")
    abandon

    assert_equal "superseded", retrieval.intent("1").disposition
  end

  def test_a_supersedes_link_from_this_intent_to_another_gives_cancelled
    droppable
    open_intent("Beta")
    supersede("1", "2")
    abandon

    assert_equal "cancelled", retrieval.intent("1").disposition
  end

  def test_a_supersedes_link_between_rulings_of_this_intent_gives_cancelled
    droppable
    supersede("1/D2", "1")
    abandon

    assert_equal "cancelled", retrieval.intent("1").disposition
  end

  %w[done abandoned].each do |status|
    define_method(:"test_a_#{status}_intent_fails") do
      open_intent(status:)

      assert_equal 3, abandon.code
    end
  end

  def test_a_live_claim_of_another_session_refuses_with_exit_3
    droppable
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    store_graphs.work.claim_node(intent_id: "1", id: "n1", by: "someone-else")

    assert_equal [3, "open"], [abandon.code, retrieval.intent("1").status]
  end
end

class IntentAbandonReasonTest < Plastic::TestCase
  include LifecycleHelper
  include IntentAbandonFixture

  %w[future in_progress].each do |status|
    define_method(:"test_a_#{status}_intent_without_the_abandon_reason_fails_names_both_forms_and_stays_#{status}") do
      droppable(reason: "", status:)
      result = abandon

      assert_equal [1, "", status], [result.code, result.out, retrieval.intent("1").status]
      assert_includes result.err, "Record why intent 1 is dropped with plastic intent note 1 'superseded by intent <id>' --kind Abandoned " \
        "or plastic intent note 1 'dropped because <reason>' --kind Abandoned."
    end
  end

  def test_an_abandon_reason_not_in_its_form_is_named_with_its_forms
    droppable(reason: "- Abandoned: no longer needed\n")
    result = abandon

    assert_equal [1, "open"], [result.code, retrieval.intent("1").status]
    assert_includes result.err, "outcome.md says 'Abandoned: no longer needed', which is not an abandon reason in the form " \
      "'Abandoned: superseded by intent <id>' or 'Abandoned: dropped because <reason>'."
  end

  def test_an_unstarted_intent_with_no_outcome_fails_and_names_the_outcome_command
    open_intent("Alpha")
    result = abandon

    assert_equal [1, "open"], [result.code, retrieval.intent("1").status]
    assert_includes result.err, "Write the summary of outcome.md with plastic intent outcome 1 --from FILE."
    assert_includes result.err, "--kind Abandoned"
  end

  def test_a_reason_naming_the_superseding_intent_closes_it
    droppable(reason: "- Abandoned: superseded by intent 2\n")

    assert_equal [0, "abandoned"], [abandon.code, retrieval.intent("1").status]
  end
end

# The tail of an abandon hands over the worktree and the branch of an intent that started.
class IntentAbandonWorktreeTest < Plastic::TestCase
  include LifecycleHelper
  include IntentAbandonFixture

  def test_abandoning_a_started_intent_in_a_repository_hands_over_its_worktree_and_keeps_a_branch_that_is_not_merged
    droppable(status: "in_progress")
    repo = register_repo
    worktree = File.join(repo, ".claude", "worktrees", "1--alpha")

    assert_call abandon, code: 0, err: "", out: ["intent: 1 abandoned\n",
      "2. Remove the worktree of intent 1 at #{worktree} from the repository at #{repo}. ",
      "3. Delete the branch plastic/1--alpha of the repository at #{repo} once it is merged. " \
      "Version control refuses a branch that is not merged: keep it, never force the deletion, and name it to the owner as a stop."]
  end

  def test_abandoning_an_unstarted_intent_in_a_repository_hands_over_no_worktree_step
    droppable(reverted: false, status: "future")
    register_repo

    result = abandon

    assert_call result, code: 0, err: "", out: ["intent: 1 abandoned\n", "1. Stop the processes and the agents that intent 1 started"]
    refute_includes result.out, "Remove the worktree"
  end
end

# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/code/intent/abandon"

class AbandonIntentTest < Plastic::TestCase
  def abandon(started: false) = run_workflow(Plastic::Workflows::Code::Intent::Abandon, graphs: session_graphs, intent_id: "1", started:)

  def session_graphs = Plastic::Graph.open(home: @plastic_home, store: "global", session: "s-1")

  def test_an_intent_with_an_outcome_is_abandoned_and_named
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n- Reverted: nothing delivered\n")
    sync_up

    outcome, context = abandon

    assert_equal [:done, ["intent: 1 abandoned"]], [outcome, context.printed]
    assert_equal "abandoned", retrieval.intent("1").status
  end

  def test_a_stale_done_fact_still_abandons
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n")
    sync_up

    run_workflow(Plastic::Workflows::Code::Intent::Abandon, graphs: session_graphs, intent_id: "1", abandon_ended: true, started: false)

    assert_equal "abandoned", retrieval.intent("1").status
  end

  def test_an_intent_without_an_outcome_fails
    open_intent

    assert_raises(Plastic::Failed) { abandon }
  end

  def test_an_abandon_with_no_supersedes_link_is_cancelled
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n- Reverted: nothing delivered\n")
    sync_up
    abandon

    assert_equal "cancelled", retrieval.intent("1").disposition
  end

  def dropped
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n- Reverted: nothing delivered\n")
    sync_up
  end

  def test_a_started_intent_in_a_repository_names_its_worktree_and_branch_for_the_tail
    dropped
    repo = register_repo

    _, context = abandon(started: true)

    assert_equal [repo, File.join(repo, ".claude", "worktrees", "1--alpha"), "plastic/1--alpha"],
      [context.worktree_repo, context.worktree_path, context.worktree_branch]
  end

  def test_an_unstarted_intent_in_a_repository_names_no_worktree
    dropped
    register_repo

    _, context = abandon

    assert_nil context.worktree_path
  end
end

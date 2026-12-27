# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/agent/shared/wind_down_intent"

# The end tail: the agent stops what the intent started, and closes the worktree and the merged branch it left.
class WindDownIntentTest < Plastic::TestCase
  REPO = "/r/plastic"
  PATH = "/r/plastic/.claude/worktrees/1--alpha"
  STOP = "1. Stop the processes and the agents that intent 1 started: servers, watchers, background jobs and subagents. " \
    "Plastic runs none of them and stops none of them."

  def wind_down(**worktree)
    facts = { worktree_repo: nil, worktree_path: nil, worktree_branch: nil }.merge(worktree)
    run_workflow(Plastic::Workflows::Agent::Shared::WindDownIntent, intent_id: "1", **facts).first
  end

  def numbered(outcome) = outcome.steps.map.with_index(1) { |step, number| "#{number}. #{step}" }

  def test_an_intent_with_no_worktree_is_handed_the_stop_step_alone
    assert_equal [STOP], numbered(wind_down)
  end

  def test_an_intent_with_a_worktree_is_handed_its_removal_and_the_deletion_of_its_merged_branch
    steps = numbered(wind_down(worktree_repo: REPO, worktree_path: PATH, worktree_branch: "plastic/1--alpha"))

    assert_equal [STOP,
      "2. Remove the worktree of intent 1 at #{PATH} from the repository at #{REPO}. " \
      "Version control refuses a worktree with uncommitted changes: keep it, never force the removal, and name it to the owner as a stop.",
      "3. Delete the branch plastic/1--alpha of the repository at #{REPO} once it is merged. " \
      "Version control refuses a branch that is not merged: keep it, never force the deletion, and name it to the owner as a stop. " \
      "Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, or as the project's history shows when neither does. " \
      "Plastic runs no version control command."], steps
  end

  def test_the_handoff_says_the_agent_winds_down_what_the_intent_started
    assert_equal "the agent winds down what the intent started", wind_down.because
  end
end

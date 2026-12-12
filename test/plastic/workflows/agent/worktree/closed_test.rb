# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/agent/worktree/closed"

# The agent closes each worktree that `worktree closed` listed.
class CloseListedWorktreesTest < Plastic::TestCase
  def test_the_agent_is_handed_the_close_of_each_listed_worktree
    outcome = run_workflow(Plastic::Workflows::Agent::Worktree::Closed).first

    assert_equal [[Plastic::Workflows::WorktreeClose::EACH], "the agent closes the worktrees that closed intents left"], [outcome.steps, outcome.because]
  end
end

# frozen_string_literal: true

require_relative "../../../agent_workflow"
require_relative "../../worktree_close"

module Plastic
  module Workflows
    module Agent
      module Worktree
        # The agent closes each worktree that `worktree closed` listed. Plastic runs no version control command, so the
        # step is never done on its own.
        class Closed < AgentWorkflow
          summary "Has the agent close the worktrees that closed intents left."
          step "close the listed worktrees", done: ->(_context) { false }, say: WorktreeClose::EACH

          outcome :handoff, offers: nil, because: "the agent closes the worktrees that closed intents left"
          outcome :done, unreachable: true, offers: nil, because: "no closed intent left a worktree"
        end
      end
    end
  end
end

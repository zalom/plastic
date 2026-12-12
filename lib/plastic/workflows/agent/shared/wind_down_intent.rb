# frozen_string_literal: true

require_relative "../../../agent_workflow"
require_relative "../../worktree_close"

module Plastic
  module Workflows
    module Agent
      module Shared
        # The agent stops what the intent started, and closes the code worktree and the merged branch the intent left.
        # Plastic runs and stops nothing, and runs no version control command.
        class WindDownIntent < AgentWorkflow
          summary "Has the agent stop what the intent started."
          step "stop what intent %{intent_id} started", done: ->(_context) { false },
            say: "Stop the processes and the agents that intent %{intent_id} started: servers, watchers, background jobs and subagents. " \
              "Plastic runs none of them and stops none of them."

          step "remove the worktree of intent %{intent_id}", done: ->(context) { context.worktree_path.nil? }, say: WorktreeClose::REMOVE
          step "delete the merged branch of intent %{intent_id}", done: ->(context) { context.worktree_path.nil? }, say: WorktreeClose::DELETE

          outcome :handoff, offers: nil, because: "the agent winds down what the intent started"
          outcome :done, unreachable: true, offers: nil, because: "nothing the intent started is left running"
        end
      end
    end
  end
end

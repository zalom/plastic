# frozen_string_literal: true

require_relative "../../../agent_workflow"
require_relative "../../../graph/work/completion/review"

module Plastic
  module Workflows
    module Agent
      module Intent
        # The agent reads the spec and the findings of every node, decides, and records the verdict.
        class Judge < AgentWorkflow
          summary "Has the agent read the spec and the findings, decide and record the verdict."
          step "judge the delivery", done: ->(context) { Plastic::Graph::Work::Completion::Review.of(context).counting? },
            say: "Start a separate judge agent that ran no node of the intent, a reasoning agent of the kind the harness picks. " \
              "Give it its own name in PLASTIC_AGENT, as no agent judges its own work and plastic intent verdict refuses an agent that ran a node. " \
              "Tell it to read spec.md and the findings of every node, " \
              "check each done criterion against the delivered work and decide: accept when every criterion holds, " \
              "revise when something falls short. It records the verdict with " \
              "plastic intent verdict %{intent_id} accept|revise TEXT. " \
              "A revise starts the next review round, and the third revise stops the intent for the owner, who can close it as done with plastic intent end %{intent_id} REASON --owner, " \
              "grant one more round with plastic intent grant or hand the last gap to a follow-up intent with plastic intent handover. Only the owner's word runs these commands."

          outcome :handoff, offers: "plastic intent verdict %{intent_id} accept|revise TEXT",
            because: "the agent judges the delivery and records the verdict"
          outcome :done, offers: nil, because: "the delivery is judged"
        end
      end
    end
  end
end

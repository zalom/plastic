# frozen_string_literal: true

require_relative "../../../code_workflow"
require_relative "../../worktree_close"

module Plastic
  module Workflows
    module Code
      module Intent
        # An abandon that stopped after the status write can be retried. An intent that started names its code worktree for
        # the tail; one that never started made none.
        class Abandon < CodeWorkflow
          summary "Marks the intent abandoned and ends its run of work."
          sets :abandon_ended, *WorktreeClose::FACTS

          read("forget the abandon of an earlier call") { |context| context[:abandon_ended] = false }
          read("name the code worktree of a started intent") { |context| WorktreeClose.read(context, worktree(context)) }

          step "abandon the intent", done: ->(context) { context.abandon_ended == true },
            changes: { work: "The intent is marked abandoned" } do |context|
            context.work.abandon_intent(context.intent_id)
            context.print("intent: #{context.intent_id} abandoned")
            context[:abandon_ended] = true
          end

          outcome :done, offers: nil, because: "intent %{intent_id} is abandoned"

          def self.worktree(context) = context.started ? Workflows::Worktree.of(context.scope, context.retrieval.intent(context.intent_id)) : nil
        end
      end
    end
  end
end

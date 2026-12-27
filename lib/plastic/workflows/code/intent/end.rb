# frozen_string_literal: true

require_relative "../../../code_workflow"
require_relative "../../../harnesses/cost_fill"
require_relative "../../../graph/work/completion/review"
require_relative "../../worktree_close"
require_relative "../../folder_close"

module Plastic
  module Workflows
    module Code
      module Intent
        # A close that stopped after the status write can be retried. The files of the intent print after the close. The owner's
        # close writes its work log line first, so the completion names the owner as its judge.
        class End < CodeWorkflow
          summary "Closes the intent and ends its run of work."
          sets :ended, :costs_filled, :folder_closed, *WorktreeClose::FACTS

          read("forget the close of an earlier call") { |context| context[:ended] = false }
          read("name the code worktree") { |context| WorktreeClose.read(context, Workflows::Worktree.of(context.scope, context.retrieval.intent(context.intent_id))) }

          step "record the owner's close", done: ->(context) { !context.owner || Plastic::Graph::Work::Completion::Review.of(context).closed_by_owner? },
            changes: { work: "The owner's close is written to the work log as one `closed_by_owner` line with the reason" } do |context|
            context.work.close_by_owner(context.intent_id, context.reason)
          end

          step "close the intent", done: ->(context) { context.ended == true },
            changes: { work: "The intent is marked done, its completion is saved and its driver claim is released" } do |context|
            context.work.close_intent(context.intent_id)
            context.print("intent: #{context.intent_id} done")
            held = context.work.release_driver(context.intent_id)
            context.print("driver claim: released, held by session #{held}") if held
            context[:ended] = true
          end

          step "import the folder of the closed intent", done: ->(context) { context.folder_closed == true },
            changes: { databases: "With store.keeps database_only, the files of the folder are read into rows", store: "With store.keeps database_only, the folder is removed once every file matches its row" } do |context|
            FolderClose.call(context)
            context[:folder_closed] = true
          end

          step "fill the cost of the runs", done: ->(context) { context.costs_filled == true },
            changes: { work: "The cost of a run of the intent that has none is filled from the harness record when it holds one" } do |context|
            runs = context.retrieval.structure.runs(context.intent_id)
            Harnesses::CostFill.new(home: context.user_home.to_s, work: context.work).call(runs)
            context[:costs_filled] = true
          end

          outcome :done, offers: nil, because: "intent %{intent_id} is closed"
        end
      end
    end
  end
end

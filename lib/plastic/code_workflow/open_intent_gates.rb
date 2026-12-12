# frozen_string_literal: true

require_relative "../workflow"

module Plastic
  class CodeWorkflow < Workflow
    # The gates of a workflow that writes into an intent that takes `takes`: a missing intent fails, an intent
    # that is done or abandoned is refused, and so is an intent that has not started. One place gives every such
    # workflow the same exits.
    module OpenIntentGates
      FIND = lambda do |context, takes|
        id = context.intent_id
        context[:intent] = context.retrieval.intent(id)
        context[:problem] = context.work.open_intent_problem(id, takes)
      end

      FUTURE = "intent %{intent_id} is future; start it with plastic intent start %{intent_id}, " \
               "or with plastic intent auto %{intent_id} for agent delivery"

      WRITES = ->(_context) { true }

      def open_intent_gates(takes)
        sets :intent, :problem
        read("check the intent") { |context| FIND.call(context, takes) }
        gate "no intent %{intent_id} in this store", stops: :failure, pass: ->(context) { !context.intent.nil? }
        gate "%{problem}", stops: :refusal, words: "the intent is done or abandoned", pass: ->(context) { context.problem.nil? }
        started_intent_gate
      end

      # Refuses the Why and the How of a future intent: they begin with plastic intent start or plastic intent auto.
      # Whether to start, and in which mode, is the owner's call, so the refusal is the owner's step.
      # It follows the gate that finds the intent. `writes:` says whether the call writes; a call that writes nothing passes.
      def started_intent_gate(writes: WRITES)
        gate FUTURE, stops: :refusal, owner: true, words: "the intent has not started", offers: "plastic intent start %{intent_id}",
          because: "the Why and the How of an intent begin when it starts",
          pass: ->(context) { context.intent.status != "future" || !writes.call(context) }
      end
    end
  end
end

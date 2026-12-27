# frozen_string_literal: true

require_relative "delivery_action"
require_relative "../knowledge/spec"

module Plastic
  module Graph
    module Work
      # The next command of one store for the intent its pick names: the
      # start of a future or approved open intent, the spec, the go-ahead, the brief, a failed node, the check or the ready
      # list. Several candidates hand the choice to the agent; none offers
      # nothing. `plastic next` and `plastic graph resume` both read it.
      class NextOffer
        CHOOSE = "Inspect plastic status, choose an intent ID, and run plastic intent brief ID."
        # Why a future intent offers its start: it refuses its Why and its How, the go-ahead among them, until it starts.
        FUTURE = "intent %{intent_id} is future; its Why phase begins with plastic intent start %{intent_id}, " \
                 "or with plastic intent auto %{intent_id} for agent delivery"

        # What the spec still lacks, or nil when it is clear.
        def self.spec_gap(spec)
          return "an open decision" if spec.open_decisions.any?

          "no done criteria" if spec.done_criteria.empty?
        end

        # The offer for an unstarted intent: intent start after the go-ahead row, and for a future intent without one,
        # which refuses the go-ahead until it starts; the owner instruction for an open intent without one.
        def self.go_ahead_offer(retrieval, id, status = "open")
          return ["plastic intent start #{id}", "intent #{id} is #{status}", nil] if retrieval.structure.approval(id)
          return ["plastic intent start #{id}", format(FUTURE, intent_id: id), nil] if status == "future"

          [nil, "the owner must give the go-ahead for intent #{id}", "Ask the owner for the go-ahead. " \
            "Only after the owner gives it, record it with plastic intent approve #{id}."]
        end

        def initialize(retrieval, pick, work: :general)
          @retrieval = retrieval
          @pick = pick
          @work = work
        end

        # The command, the reason and the handoff text; the handoff is nil
        # unless the next step is the agent's, and then the command is nil.
        def call
          return [nil, "choose the intent to work on", CHOOSE] if @pick.ambiguous?
          return none_offer if @pick.none?

          for_intent(@pick.intent)
        end

        private

        def none_offer
          id, needed = @pick.first_wait
          return [nil, "nothing is open", nil] unless id

          [nil, "nothing is ready: intent #{id} waits on #{needed.map { |each| "intent #{each}" }.join(", ")}", nil]
        end

        def for_intent(intent)
          id = intent.intent_id
          open = intent.unstarted?
          gap = gap_of(id) unless open && approved?(id)
          return ["plastic intent spec #{id}", "intent #{id} has #{gap}", nil] if gap
          return self.class.go_ahead_offer(@retrieval, id, intent.status) if open

          DeliveryAction.new(@retrieval, id, work: @work).call
        end

        def gap_of(id) = self.class.spec_gap(Knowledge::Spec.new(@retrieval, id))

        def approved?(id) = !@retrieval.structure.approval(id).nil?
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../graph/work/completion/review"

module Plastic
  module Workflows
    # The gate that stops a workflow once the review rounds of the intent are used, and the commands the owner chooses from.
    module ReviewRound
      CHOICES = "the owner decides between closing the intent as done with plastic intent end %{intent_id} REASON --owner, " \
        "abandoning it with plastic intent abandon %{intent_id}, a follow-up intent with plastic intent handover %{intent_id} FOLLOW_UP REASON --owner, " \
        "and one more round with plastic intent grant %{intent_id} REASON --owner"
      MESSAGE = "the review rounds of intent %{intent_id} are used; #{CHOICES}".freeze

      def review_round_gate = gate(MESSAGE, stops: :refusal, owner: true, pass: ->(context) { !Graph::Work::Completion::Review.of(context).used_up? })
    end
  end
end

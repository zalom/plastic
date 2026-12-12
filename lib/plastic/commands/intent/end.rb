# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Intent
      # Closes a delivered intent once the rows, the verdict and outcome.md allow it, and hands over what is missing. Once the
      # review rounds are used, REASON with --owner is the owner's word that the work is done, in place of the verdict.
      class End < Routine
        intent_subject
        argument :reason, label: "REASON", text: "why the owner closes an intent whose review rounds are used", rest: true, optional: true
        option :owner, switch: "--owner", default: false, text: "the owner's word that the work is done: a reason without it closes nothing"
        writes :work, :retrieval
        prints :intent
        reads :knowledge
        backs_up_first

        workflow :code_prepare_ending do
          on :unverified, next: :agent_check_delivery
          on :closed, next: :noop
          on :ready, next: :code_close_intent
          on :agent_needed, next: :agent_finish_intent
        end
        workflow :agent_finish_intent, next: :noop
        workflow :agent_check_delivery, next: :noop
        workflow :code_close_intent do
          on :done, next: :agent_wind_down_intent
        end
        workflow :agent_wind_down_intent, next: :noop

        def call(*)
          raise Usage, "a reason closes the intent on the owner's word: pass --owner" if parsed[:reason] && !parsed[:owner]
          raise Usage, "the owner's close needs the owner's REASON" if parsed[:owner] && !parsed[:reason]

          super
        end
      end
    end
  end
end

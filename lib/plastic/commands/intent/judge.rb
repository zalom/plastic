# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Intent
      # Prints the steps that start a reasoning judge for an intent, and where its verdict is recorded.
      class Judge < Routine
        works_when_paused
        intent_subject
        reads :work

        workflow :code_prepare_judge do
          on :judging, next: :agent_judge_intent
          on :accepted, next: :noop
        end
        workflow :agent_judge_intent, next: :noop
      end
    end
  end
end

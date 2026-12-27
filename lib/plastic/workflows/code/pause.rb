# frozen_string_literal: true

require_relative "../../code_workflow"
require_relative "../pause_setting"

module Plastic
  module Workflows
    module Code
      # Turns the pause on: Plastic stays installed, and every agent only knows that it is paused.
      class Pause < CodeWorkflow
        extend PauseSetting

        clear_declarations

        sets_the_pause true

        outcome :done, because: Plastic::Pause::SENTENCE
      end
    end
  end
end

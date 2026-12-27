# frozen_string_literal: true

require_relative "../../code_workflow"
require_relative "../pause_setting"

module Plastic
  module Workflows
    module Code
      # Turns the pause off, so Plastic works for every agent again.
      class Unpause < CodeWorkflow
        extend PauseSetting

        clear_declarations

        sets_the_pause false

        outcome :done, offers: "plastic next", because: "Plastic is not paused; pick up the work"
      end
    end
  end
end

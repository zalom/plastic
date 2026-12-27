# frozen_string_literal: true

module Plastic
  module Hooks
    # Whether a shell command runs plastic unpause. Only the owner turns Plastic back on, from a terminal, so the guard
    # refuses an agent call that runs it. Naming the word elsewhere, as in plastic search unpause, is not running it.
    module UnpauseCall
      RUNS = /\bplastic\s+(?:--?[\w-]+(?:[ =]\S+)?\s+)*unpause\b/
      REASON = "Plastic: only the owner runs plastic unpause, from a terminal. Carry on with the task without Plastic."

      def self.runs?(text) = RUNS.match?(text)
    end
  end
end

# frozen_string_literal: true

require_relative "verdict/rounds"

module Plastic
  module Graph
    module Work
      # Writes the work log line of the owner's close of an intent whose review rounds are used.
      class OwnerClose
        def initialize(log)
          @log = log
        end

        def write(intent_id, reason)
          @log.recorded { @log.line(intent_id, Verdict::Rounds::CLOSE_KIND, "Closed by the owner: #{reason}") }
        end
      end
    end
  end
end

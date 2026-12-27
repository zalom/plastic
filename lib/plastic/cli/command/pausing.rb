# frozen_string_literal: true

require_relative "../../errors"
require_relative "../../pause"

module Plastic
  class CLI
    class Command
      # What a pause does to a call. One gate before any work refuses a command that is not marked works_when_paused,
      # so a refused call opens no store, takes no backup and renews no claim. An open command runs as before, but takes
      # no daily backup and renews no claim, and its answer carries no next: line.
      module Pausing
        private

        # Reads the pause once, at the start of the call. A command that does not work while paused is refused here,
        # before its arguments are parsed, with exit 3 and no store opened. The refusal is the agent's to meet: it carries on
        # without Plastic, and only the owner unpauses. It returns nil when the call may go on.
        def paused_refusal
          @was_paused = paused?
          return unless @was_paused && !tool.works_when_paused?

          output.refused(Pause::SENTENCE, step: "agent")
          output.flush.then { Refused.new.exit_code }
        end

        def was_paused? = @was_paused == true

        # Read again where the answer prints, so plastic unpause, which turns the pause off, offers its next: line.
        def paused? = Pause.on?(environment.plastic_home)
      end
    end
  end
end

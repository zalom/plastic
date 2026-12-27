# frozen_string_literal: true

require_relative "../routine"

module Plastic
  module Commands
    # Pauses Plastic for every agent on this machine: the hooks only say so, and the commands that start, claim or
    # record work refuse. It runs again cleanly and runs while paused.
    class Pause < Routine
      opens_no_store
      skips_daily_backup
      renews_no_claims
      works_when_paused

      workflow :code_pause, next: :noop
    end
  end
end

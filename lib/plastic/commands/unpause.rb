# frozen_string_literal: true

require_relative "../routine"

module Plastic
  module Commands
    # Turns Plastic back on after plastic pause. It runs again cleanly.
    class Unpause < Routine
      opens_no_store
      skips_daily_backup
      renews_no_claims
      works_when_paused

      workflow :code_unpause, next: :noop
    end
  end
end

# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Worktree
      # Lists the code worktrees that done or abandoned intents left on disk, and hands the agent the steps that close
      # each. It reads the rows and the disk, changes nothing and renews no claim.
      class Closed < Routine
        works_when_paused
        opens_no_store
        renews_no_claims

        option :stores, switch: "--stores LIST", text: "the stores to read, comma separated: registered projects or global; the call's own store when left out"

        workflow :code_list_closed_worktrees do
          on :nothing, next: :noop
          on :found, next: :agent_close_worktrees
        end
        workflow :agent_close_worktrees, next: :noop
      end
    end
  end
end

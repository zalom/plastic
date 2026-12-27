# frozen_string_literal: true

require_relative "../../routine"
require_relative "../../cli/one_store"
require_relative "../../cli/streaming_scope"

module Plastic
  module Commands
    module Store
      # Copies one registered store's databases into a new backup folder.
      class Backup < Routine
        works_when_paused
        include CLI::OneStore

        writes :work
        changes(work: KEPT_RUN_WORDS)

        option :databases, switch: "--databases LIST", text: "the databases to copy, comma separated; all of them when left out"
        option :live, switch: "--live", default: false, text: "print each line of the backup log as it is written"
        option :dry_run, switch: "--dry-run", default: false, text: "preview the backup without writing a folder"

        workflow :code_preview_backup do
          on :done, next: :noop
          on :continue, next: :code_backup
        end
        workflow :code_backup, next: :noop

        private

        def check_call = database_list

        def new_scope = CLI::StreamingScope.for(environment, slug: parsed[:project], output: (parsed[:live] ? output : nil))
      end
    end
  end
end

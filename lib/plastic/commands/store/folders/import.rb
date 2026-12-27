# frozen_string_literal: true

require_relative "../../../routine"

module Plastic
  module Commands
    module Store
      # The commands that work on the intent folders of a store.
      module Folders
        # Takes the folders of closed intents into the rows and removes them, after a check of every file.
        # A file with no row, or whose bytes differ from its row, stops the call, exit 3, and every such file is listed.
        class Import < Routine
          backs_up_first

          holds_store_lock

          reads :work
          writes :knowledge, :retrieval

          option :dry_run, switch: "--dry-run", default: false, text: "do the import in a disposable copy and print the counts a real run would"

          workflow :code_import_folders, next: :noop
        end
      end
    end
  end
end

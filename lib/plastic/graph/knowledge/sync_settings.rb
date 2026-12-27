# frozen_string_literal: true

require_relative "sync_selection"
require_relative "store_path"

module Plastic
  module Graph
    module Knowledge
      # How a store's sync and import behave on this machine: which files of an
      # intent folder it reads, whether an import removes the files it read, and
      # whether a file under resources/ that changed since its last print is kept as
      # written by the commands that print, sync.keep_resources_edits, off unless set. `keeps` is the setting store.keeps:
      # database_and_disk prints every file, database_only prints none.
      SyncSettings = Data.define(:selection, :remove_after_import, :keep_resources_edits, :keeps) do
        DATABASE_ONLY = "database_only"
        DATABASE_AND_DISK = "database_and_disk"

        def initialize(keeps: DATABASE_AND_DISK, **fields) = super

        def self.none = new(selection: SyncSelection.none, remove_after_import: false, keep_resources_edits: false)

        def database_only? = keeps == DATABASE_ONLY

        # The same settings, with the recorded reports read from the store `database`.
        def for_store(database) = with(selection: selection.for_store(database))

        # Whether a command that prints leaves the file at `path` as written when it changed since its last print.
        def keeps_edit?(path) = keep_resources_edits && StorePath.resource?(path)
      end
    end
  end
end

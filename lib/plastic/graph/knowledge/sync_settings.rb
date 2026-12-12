# frozen_string_literal: true

require_relative "sync_selection"
require_relative "store_path"

module Plastic
  module Graph
    module Knowledge
      # How a store's sync and import behave on this machine: which files of an
      # intent folder it reads, whether an import removes the files it read, and
      # whether a file under resources/ that changed since its last print is kept as
      # written by the commands that print, sync.keep_resources_edits, off unless set.
      SyncSettings = Data.define(:selection, :remove_after_import, :keep_resources_edits) do
        def self.none = new(selection: SyncSelection.none, remove_after_import: false)

        def initialize(keep_resources_edits: false, **settings) = super

        # The same settings, with the recorded reports read from the store `database`.
        def for_store(database) = with(selection: selection.for_store(database))

        # Whether a command that prints leaves the file at `path` as written when it changed since its last print.
        def keeps_edit?(path) = keep_resources_edits && StorePath.resource?(path)
      end
    end
  end
end

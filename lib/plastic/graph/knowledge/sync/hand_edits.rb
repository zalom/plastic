# frozen_string_literal: true

require_relative "entry"
require_relative "readability"

module Plastic
  module Graph
    module Knowledge
      class Sync
        # The printed files a person edited, for the prints a command declares. A core file that no row holds is edited
        # when it is on disk; no rows print it again, so it gets no reason and sync up says why it cannot read it.
        class HandEdits
          # The paths of the `edited` prints whose rows print them again: not a core file that no row holds, nor an index
          # this home never printed.
          def self.reprintable(edited, printed)
            edited.select(&:sha256).map(&:path).reject { |path| path == StoreFolder::INDEX && !printed[path] }
          end

          def initialize(retrieval, folder, databases, prints)
            @retrieval = retrieval
            @folder = folder
            @databases = databases
            @prints = prints
          end

          # Each hand edited path with the reason sync up cannot read it, or nil when it can or when sync up prints it again.
          def call
            return {} if @folder.database_only?

            printed = @retrieval.stored.printed
            edited = @prints.select { |print| hand_edited?(print, printed) }
            unreadable = Readability.new(@folder, @retrieval, @databases).call(self.class.reprintable(edited, printed))
            edited.map(&:path).to_h { |path| [path, unreadable[path]] }
          end

          # The prints a call writes: a file under resources/ that changed since its last print is left as written when
          # sync.keep_resources_edits is on, and the rows keep their copy until a read takes the file in.
          def printable
            printed = @retrieval.stored.printed
            @prints.reject { |print| kept?(print.path) && edited?(print, printed) }
          end

          private

          # A changed file the call checks: with sync.keep_resources_edits on, no file under resources/.
          def hand_edited?(print, printed) = !kept?(print.path) && edited?(print, printed)

          def kept?(path) = @folder.sync.keeps_edit?(path)

          def edited?(print, printed)
            path = print.path
            Entry.for(@folder, path, printed[path], print).hand_edited?
          end
        end
      end
    end
  end
end

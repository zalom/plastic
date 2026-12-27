# frozen_string_literal: true

require_relative "../sync"
require_relative "check"
require_relative "removal"
require_relative "run"

module Plastic
  module Graph
    module Knowledge
      module Folders
        # Takes the folders of closed intents into the rows and removes them. Every file is read into rows by sync up (text into
        # documents, binary, scratch and reference files whole into sqlar), the bytes of every file are compared with its row, and
        # only when every file matches does the removal start. An open intent keeps its folder. `folder` reads every file.
        class Import
          def initialize(folder, retrieval, databases)
            @folder = folder
            @retrieval = retrieval
            @databases = databases
            @sync = Sync.new(folder:, retrieval:, databases:)
          end

          def call(only: nil)
            intents = closed_intents(only)
            read = read_into_rows(intents)
            checked = Check.new(@folder, @retrieval).call(intents)
            return Run.refused(read, checked) unless checked.problems.empty?

            removed(read, checked, intents)
          end

          private

          # The closed intents, or the one named by `only`, whose folders are on disk; an archived intent has no folder.
          def closed_intents(only)
            closed = @retrieval.unarchived_intents.select(&:closed?)
            named = only ? closed.select { |intent| intent.intent_id == only } : closed
            named.select { |intent| on_disk?(intent) }
          end

          def on_disk?(intent) = Dir.exist?(@folder.path(intent.dir))

          def read_into_rows(intents)
            plan = @sync.plan(:up)
            failure = plan.failure
            raise Invalid, failure if failure

            prefixes = intents.map { |intent| "#{intent.dir}/" }
            paths = plan.entries_for(:read).map(&:path).select { |path| path.start_with?(*prefixes) }
            lines = @sync.read(paths)
            @retrieval.reindex(intents.map(&:intent_id)) unless lines.empty?
            lines.size
          end

          def removed(read, checked, intents)
            files, folders, kept, bytes = Removal.new(@folder).call(checked, intents.map(&:dir))
            Run.new(read:, checked: checked.files.size, removed: files, folders:, kept:, bytes:, problems: [])
          end
        end
      end
    end
  end
end

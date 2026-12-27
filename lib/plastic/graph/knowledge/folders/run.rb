# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      module Folders
        # What one import of the folders of closed intents did: the files read into rows, the files whose bytes the rows hold,
        # the files and folders removed, the files kept and the bytes removed, and the files that stopped it.
        Run = Data.define(:read, :checked, :removed, :folders, :kept, :bytes, :problems) do
          def self.refused(read, checked) = new(read:, checked: checked.files.size, removed: 0, folders: 0, kept: [], bytes: 0, problems: checked.problems)

          def refused? = !problems.empty?

          # Nothing was on disk to import: no file read, checked, or refused.
          def idle? = checked.zero? && read.zero? && problems.empty?

          def lines
            return problems.map { |problem| "not imported: #{problem}" } if refused?

            [*kept.map { |path| "kept: #{path} changed after the check" }, summary]
          end

          def summary = "folders import: read #{read} files, checked #{checked}, removed #{removed} files and #{folders} folders, #{bytes} bytes, kept #{kept.size}"
        end
      end
    end
  end
end

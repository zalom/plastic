# frozen_string_literal: true

require_relative "move"

module Plastic
  module Graph
    module Knowledge
      module Resources
        # The conflicts among the moves of a repair, read from the store folder `folder`: files with different bytes that
        # would move to one target, and a target on disk that holds other bytes than the file that would move onto it.
        # Each conflict is one line of the refusal. Files with the same bytes that would move to one target are no
        # conflict: one of them moves and the others merge into it. An empty .gitkeep placeholder is no conflict either: the
        # repair removes it and never moves it.
        class Conflicts
          ASK = "move all but one of them away, then run plastic intent repair again"

          # The paths in one phrase: "a and b", "a, b and c".
          def self.listed(paths) = "#{paths[0...-1].join(", ")} and #{paths.last}"

          def initialize(folder, moves)
            @folder = folder
            @moves = moves.reject { |move| move.placeholder?(folder) }
          end

          # One line for each conflict, the moves of each target in turn.
          def refusals = @moves.group_by(&:to).flat_map { |to, moves| [*shared(to, moves), *onto_disk(moves)] }

          private

          # The line of the files with different bytes that would move to `to`, or none.
          def shared(to, moves)
            froms = moves.map(&:from).sort
            "#{Conflicts.listed(froms)} would move to #{to}, and their bytes differ; #{ASK}" if differ?(froms)
          end

          # Whether the files at `paths` do not all hold the same bytes.
          def differ?(paths) = paths.map { |path| @folder.digest(path) }.uniq.size > 1

          # The line of each move onto a target on disk that holds other bytes.
          def onto_disk(moves) = moves.select { |move| move.onto_other_bytes?(@folder) }.map(&:refusal)
        end
      end
    end
  end
end

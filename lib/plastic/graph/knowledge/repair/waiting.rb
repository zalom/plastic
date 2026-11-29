# frozen_string_literal: true

require_relative "removal"

module Plastic
  module Graph
    module Knowledge
      module Repair
        # The old plan, checklist and action files of one intent folder that a repair leaves where they are while the
        # rebuild of old intents is off, by path inside the folder.
        Waiting = Data.define(:dir, :files) do
          # The command that turns the rebuild on.
          def self.on = "plastic config set repair.rebuild true"

          # Why the files stay, and how to rebuild them.
          def self.why = "the rebuild of old intents is off; #{on} turns it on"

          # One Waiting for each intent folder of the paths, in the order of the folders.
          def self.of(paths)
            removals = paths.map { |path| Removal.new(path) }
            removals.group_by(&:dir).sort.map { |dir, found| new(dir:, files: found.map(&:inside).sort) }
          end

          # The line a repair and its preview print for the folder.
          def line = "left #{dir}: #{files.join(", ")} (#{Waiting.why})"
        end
      end
    end
  end
end

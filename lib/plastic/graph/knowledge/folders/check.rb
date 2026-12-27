# frozen_string_literal: true

require_relative "../prints"

module Plastic
  module Graph
    module Knowledge
      module Folders
        # What the check of the folders of closed intents found: each file whose bytes its row holds with the hash of those bytes,
        # the machine state no row holds, and a line for each file that stopped the check.
        Checked = Data.define(:files, :junk, :problems) do
          def self.none = new(files: {}, junk: [], problems: [])

          def self.problem(rel, held) = held.key?(rel) ? "#{rel}: its bytes differ from its row" : "#{rel}: no row holds it"

          # The machine's own files, such as .DS_Store, which no row holds and the store never keeps.
          def self.junk?(rel) = File.basename(rel).match?(StoreFolder::SKIPPED)

          def merge(other) = Checked.new(files: files.merge(other.files), junk: junk + other.junk, problems: problems + other.problems)
        end

        # Compares the bytes of every file of the folders of closed intents with the print of its rows. A file the last print wrote and nobody changed
        # since is in the rows too: the rows moved on from it, and the file holds nothing they do not.
        class Check
          def initialize(folder, retrieval)
            @folder = folder
            @retrieval = retrieval
          end

          def call(intents) = intents.map { |intent| of(intent) }.reduce(Checked.none) { |all, one| all.merge(one) }

          private

          def of(intent)
            held = held_by_path(intent)
            files, junk = on_disk(intent.dir).partition { |rel| !Checked.junk?(rel) }
            verified, other = files.partition { |rel| in_rows?(rel, held) }
            Checked.new(files: verified.to_h { |rel| [rel, @folder.digest(rel)] }, junk:, problems: other.map { |rel| Checked.problem(rel, held) })
          end

          # A file is in the rows when its bytes are the print of its rows, or the last print of the file, which the rows have moved on from.
          def in_rows?(rel, held)
            digest = @folder.digest(rel)
            digest == held[rel] || digest == printed[rel]
          end

          def printed = (@printed ||= @retrieval.stored.printed)

          def held_by_path(intent) = Prints.of_intent(@retrieval, intent).to_h { |print| print.to_h.values_at(:path, :sha256) }

          def on_disk(dir) = Dir.glob("**/*", File::FNM_DOTMATCH, base: @folder.path(dir)).map { |rel| "#{dir}/#{rel}" }.select { |rel| @folder.exist?(rel) }.sort
        end
      end
    end
  end
end

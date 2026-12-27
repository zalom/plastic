# frozen_string_literal: true

require_relative "conflicts"
require_relative "intent_sort"
require_relative "../../../errors"

module Plastic
  module Graph
    module Knowledge
      module Resources
        # What sorting one store folder into the resources layout would do: the moves, the files whose links
        # change and the links it leaves. It reads the folder and writes nothing. Given the store's `reports`, it also moves
        # each report that is neither recorded nor mandatory to resources/tmp/ and names it. Each link it rewrites in a core
        # file of an intent of `closed`, the ids of the done and abandoned intents, is an amendment. Only the files of the
        # intent folders of `only` move, of every folder when it is nil. The links of every folder but the ones of `held`
        # follow them, and a held folder is never read.
        class SortPlan
          UNASKED = "neither recorded nor mandatory"

          # The ids of the done and abandoned intents of `retrieval`.
          def self.closed(retrieval) = retrieval.intents.select(&:closed?).to_set(&:intent_id)

          def initialize(folder, reports: nil, closed: Set.new, only: nil, held: Set.new)
            @folder = folder
            @reports = reports
            @closed = closed
            @only = only
            @held = held
          end

          # Whether the files of the intent folder `dir` move.
          def moving?(dir) = @only.nil? || @only.include?(dir)

          # Refused when files with different bytes would move to one target, or a target holds other bytes than the file
          # that would move onto it; the refusal names every such conflict, one per line.
          def moves = (@moves ||= intents.flat_map(&:moves).tap { |all| refuse_conflicts(all) })

          def empty? = moves.empty?

          # Every move of the store by old path, the unchecked plan the links are recomputed against.
          def moved = (@moved ||= intents.flat_map(&:moves).to_h { |move| [move.from, move.to] })

          # The store paths that a recorded or mandatory report of any intent links to: none of them moves.
          def kept = (@kept ||= intents.flat_map { |intent| intent.listed_targets.to_a }.to_set)

          def rewrites = intents.flat_map(&:rewrites)

          def unresolved = intents.flat_map(&:unresolved)

          def changed = intents.flat_map(&:changed)

          # The Markdown and HTML files of the folders it moves whose bytes are not text: their links are not read.
          def unread = intents.flat_map(&:unread)

          def amendments = intents.flat_map(&:amendments).select { |amendment| @closed.include?(amendment.intent_id) }

          # One line for each report the sort moves out of resources/output/reports/.
          def unasked = unasked_moves.map { |move| "moved #{move.from} to #{move.to}: #{UNASKED}" }

          private

          def unasked_moves = (@unasked_moves ||= intents.flat_map(&:unasked).to_set)

          def refuse_conflicts(moves)
            refusals = Conflicts.new(@folder, moves).refusals
            raise Refused, refusals.join("\n") unless refusals.empty?
          end

          def intents = (@intents ||= (@folder.intent_dirs - @held.to_a).map { |dir| IntentSort.new(@folder, dir, self, @reports) })
        end
      end
    end
  end
end

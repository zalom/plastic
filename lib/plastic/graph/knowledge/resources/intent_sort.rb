# frozen_string_literal: true

require_relative "amendment"
require_relative "classification"
require_relative "known_files"
require_relative "link_rewrite"
require_relative "move"
require_relative "../legacy_path"
require_relative "../reports"

module Plastic
  module Graph
    module Knowledge
      module Resources
        # The sort of one intent folder: the files that move, and the text of the files whose links change.
        # Paths are relative to the store folder. Given the store's `reports`, a file of resources/output/reports/ that is
        # neither recorded nor mandatory moves to resources/tmp/, unless it is a part in the folder of such a report or a
        # links file at the root; with none, the reports folder is left as it is. A recorded or mandatory report is never
        # rewritten. `plan` is the sort of the whole store: its moves by old path, and the paths it keeps, which a recorded
        # or mandatory report of any intent links to. A kept file stays where it is.
        class IntentSort
          Rewrite = Data.define(:path, :text, :was) do
            def undo(folder) = (folder.write(path, was) if folder.exist?(path))
          end
          Linked = Data.define(:rel, :was, :found) do
            def rewrite(dir, moved) = Rewrite.new(moved.fetch("#{dir}/#{rel}", "#{dir}/#{rel}"), found.text, was)

            def changed? = found.text != was

            def unresolved_in(dir) = found.unresolved.map { |link| "#{dir}/#{rel}: #{link}" }

            def changed_in(dir) = found.changed.map { |link| "#{dir}/#{rel}: #{link}" }

            # One amendment for each changed link of the file, which `landed` names where the repair puts it.
            def amendments(intent_id, dir, landed) = found.changed.uniq.map { |change| Amendment.new(intent_id, dir, landed, change, found.text) }
          end

          def self.linked?(rel) = %w[md html].include?(File.extname(rel).delete_prefix(".").downcase) && !LegacyPath.legacy?(rel)

          def initialize(folder, dir, plan, reports = nil)
            @folder = folder
            @dir = dir
            @plan = plan
            @reports = reports
          end

          def moves = (@plan.moving?(@dir) ? destinations : {}).map { |from, to| Move.new("#{@dir}/#{from}", "#{@dir}/#{to}") }

          # The moves of the reports that are neither recorded nor mandatory.
          def unasked = moves.select { |move| Knowledge::Reports.report?(move.inside_from) }

          def rewrites = results.select(&:changed?).map { |linked| linked.rewrite(@dir, @plan.moved) }

          # The links of this folder left as they are, listed only when the call repairs this folder.
          def unresolved = @plan.moving?(@dir) ? results.flat_map { |linked| linked.unresolved_in(@dir) } : []

          def changed = results.flat_map { |linked| linked.changed_in(@dir) }

          # The links the repair rewrites in the core files, the old intent file among them under its new name.
          def amendments
            results.map { |linked| [linked, landed(linked.rel)] }.select { |_, rel| Layout.core?(rel) }
              .flat_map { |linked, rel| linked.amendments(intent_id, @dir, rel) }
          end

          # Where the file `rel` is once the repair is done.
          def landed(rel) = @plan.moving?(@dir) ? destinations.fetch(rel, rel) : rel

          # The store paths that a recorded or mandatory report of this intent links to.
          def listed_targets
            @listed_targets ||= files.select { |rel| IntentSort.linked?(rel) && listed?(rel) }
              .flat_map { |rel| LinkRewrite.targets("#{@dir}/#{rel}", text(rel)) }.to_set
          end

          private

          def files = (@files ||= Dir.glob("**/*", File::FNM_DOTMATCH, base: @folder.path(@dir)).select { |rel| @folder.exist?("#{@dir}/#{rel}") }.sort)

          def destinations = (@destinations ||= files.to_h { |rel| [rel, destination(rel)] }.compact)

          def destination(rel) = (Classification.destination(rel) || unasked_destination(rel) unless @plan.kept.include?("#{@dir}/#{rel}"))

          def unasked_destination(rel)
            return unless @reports && Knowledge::Reports.report?(rel) && !Classification.machine?(rel) && !report_file?(rel)

            "#{Layout.resource(:tmp)}#{rel.delete_prefix(Knowledge::Reports::FOLDER)}"
          end

          # Whether the file `rel` of the reports folder is in the layout: a recorded or mandatory report, a part in the
          # folder of one, or a links file at the root.
          def report_file?(rel) = listed?(rel) || Knowledge::Reports.links?(rel) || report_folders.any? { |dir| rel.start_with?(dir) }

          def report_folders = (@report_folders ||= @reports.folders(intent_id, files))

          def intent_id = SyncSelection.intent_of(@dir)

          def listed?(rel) = !@reports.nil? && Knowledge::Reports.report?(rel) && @reports.listed?(intent_id, rel)

          def text(rel) = @folder.read("#{@dir}/#{rel}").force_encoding(Encoding::UTF_8)

          def rewriter = (@rewriter ||= LinkRewrite.new(@plan.moved, KnownFiles.new(@folder)))

          # A listed report keeps its bytes: its links are read against no move.
          def rewriter_of(rel) = listed?(rel) ? LinkRewrite.new({}, KnownFiles.new(@folder)) : rewriter

          def results
            @results ||= files.select { |rel| IntentSort.linked?(rel) }.map do |rel|
              was = text(rel)
              Linked.new(rel, was, rewriter_of(rel).call("#{@dir}/#{rel}", was))
            end
          end
        end
      end
    end
  end
end

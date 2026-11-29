# frozen_string_literal: true

require_relative "../check"
require_relative "../../graph/knowledge/repair/plan"
require_relative "../../graph/knowledge/repair/revisions"

module Plastic
  module Doctor
    class FolderLayout
      # One intent folder that breaks the layout, read from the repair plan: the files outside the layout, the retired
      # files, its old revisions.md, and the old plan files it leaves while the rebuild is off. A revisions.md the repair
      # cannot read is a finding of its own, left to a person, and the files left for the rebuild one that names the setting.
      BrokenFolder = Data.define(:dir, :outside, :retired, :revisions, :unreadable, :waiting) do
        # The rows of the folder, as findings of `layout`.
        def checks(layout)
          label = "layout #{layout.slug} #{File.basename(dir)}:"
          [(layout.finding(label, problems.join("; ")) unless problems.empty?), waiting_check(label), unreadable_check(label)].compact
        end

        private

        def problems
          [("outside the layout: #{outside.sort.join(", ")}" unless outside.empty?), ("retired: #{retired.sort.join(", ")}" unless retired.empty?),
            ("revisions.md holds entries that belong in the work log" if revisions)].compact
        end

        def waiting_check(label)
          return if waiting.empty?

          Check.finding(label, "left for the rebuild of old intents, which is off: #{waiting.join(", ")}", Graph::Knowledge::Repair::Waiting.on)
        end

        def unreadable_check(label)
          return unless unreadable

          Check.finding(label, "#{unreadable} #{Graph::Knowledge::Repair::Plan::UNREADABLE}", "fix #{unreadable} by hand, then run plastic doctor again")
        end
      end

      # The intent folders of a repair plan that break the layout, each as a BrokenFolder, in the order of their names.
      class BrokenFolders
        def initialize(plan, folder)
          @plan = plan
          @folder = folder
        end

        def to_a = (outside.keys | retired.keys | revisions.keys | waiting.keys).sort.map { |dir| broken(dir) }

        private

        def broken(dir) = BrokenFolder.new(dir:, outside: outside.fetch(dir, []), retired: retired.fetch(dir, []), waiting: waiting.fetch(dir, []), **revision(dir))

        def outside = (@outside ||= @plan.moves.group_by { |move| move.from.delete_suffix("/#{move.inside_from}") }.transform_values { |moves| moves.map(&:inside_from) })

        def retired = (@retired ||= @plan.removals.group_by(&:dir).transform_values { |removals| removals.map(&:inside) })

        def waiting = (@waiting ||= @plan.waiting.to_h { |found| [found.dir, found.files] })

        def revisions = (@revisions ||= @plan.revision_files.to_h { |path| [File.dirname(path), path] })

        # The revisions.md of the folder, under :revisions when the repair can read it and under :unreadable when not.
        def revision(dir)
          path = revisions[dir]
          readable = path.nil? || Graph::Knowledge::Repair::Revisions.new(@folder.read(path).force_encoding(Encoding::UTF_8)).readable?
          readable ? { revisions: path, unreadable: nil } : { revisions: nil, unreadable: path }
        end
      end
    end
  end
end

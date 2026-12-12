# frozen_string_literal: true

require_relative "../../../code_workflow"
require_relative "../../../graph"
require_relative "../../store_names"
require_relative "../../worktree"

module Plastic
  module Workflows
    module Code
      module Worktree
        # Lists each code worktree folder that a done or abandoned intent left on disk in the named stores. It reads the
        # rows and the disk and changes nothing: the agent closes what it lists.
        class Closed < CodeWorkflow
          extend StoreNames

          CLOSED = %w[done abandoned].freeze

          # One worktree a closed intent left, and its line.
          Left = Data.define(:store, :intent_id, :title, :status, :repository, :worktree, :branch) do
            def line = "worktree: #{worktree}, branch #{branch}, repository #{repository}, store #{store}, intent #{intent_id} #{title}, #{status}"
          end

          clear_declarations

          summary "Lists the worktrees that done or abandoned intents left on disk."
          sets :left

          read("refuse --stores with --project") { |context| refuse_project(context) }

          read "list the worktrees that closed intents left" do |context|
            left = store_slugs(context).flat_map { |slug| left_in(context, slug) }
            left.each { |row| context.print(row.line) }
            context.data("worktrees", left.map { |row| row.to_h.transform_keys(&:to_s) })
            context[:left] = left
          end

          outcome :nothing, if: ->(context) { context.left.empty? }, offers: nil, because: "no done or abandoned intent left a worktree"
          outcome :found, offers: nil, because: "a done or abandoned intent left a worktree on disk"

          def self.left_in(context, slug)
            scope = context.scope
            retrieval = Plastic::Graph.open(home: scope.plastic_home, store: slug, session: context.session, clock: context.clock).retrieval
            retrieval.intents.select { |intent| CLOSED.include?(intent.status) }.filter_map do |intent|
              found = Workflows::Worktree.of(scope, intent, slug)
              left(slug, intent, found) if found && File.directory?(found.path)
            end
          end

          def self.left(slug, intent, found)
            Left.new(store: slug, intent_id: intent.intent_id, title: intent.title, status: intent.status, repository: found.repo,
              worktree: found.path, branch: found.branch)
          end
        end
      end
    end
  end
end

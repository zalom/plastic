# frozen_string_literal: true

require_relative "../../../code_workflow"
require_relative "../../lines"
require_relative "../../run_times"
require_relative "../../shown_node"

module Plastic
  module Workflows
    module Code
      module Graph
        # Prints each node with its findings, each need and each run from the rows, and gives the same as data
        # for a JSON answer. It never reads or writes graph.json.
        class Show < CodeWorkflow
          clear_declarations

          sets :intent

          read "find the intent" do |context|
            context[:intent] = context.retrieval.intent(context.intent_id)
          end

          gate "no intent %{intent_id} in this store", stops: :failure, pass: ->(context) { !context.intent.nil? }

          read "print each node" do |context|
            nodes = ShownNode.all(context.retrieval.structure, context.intent_id)
            nodes.flat_map(&:lines).each { |line| context.print(line) }
            context.data("nodes", nodes.map(&:fields))
          end

          read "print each need" do |context|
            needs = context.retrieval.structure.edges(context.intent_id).select(&:needs?)
            needs.each { |edge| context.print("edge: #{edge.from} to #{edge.to}") }
            context.data("edges", needs.map { |edge| { "from" => edge.from, "to" => edge.to } })
          end

          read "print each run" do |context|
            runs = context.retrieval.structure.runs(context.intent_id)
            runs.each { |run| context.print(Lines.run_line(run)) }
            context.data("runs", runs.map { |run| run_data(run) })
          end

          # A run as data for a JSON answer: its node, number, start, end and length in whole seconds, nil while it runs.
          def self.run_data(run)
            started, ended = run.started_at, run.ended_at
            { "node" => run.node_id, "number" => run.number, "started_at" => Plastic.local(started), "ended_at" => (Plastic.local(ended) if ended), "length_seconds" => (RunTimes.seconds(started, ended) if ended) }
          end

          outcome :done, offers: "plastic graph ready %{intent_id}", because: "the rows hold this graph"
        end
      end
    end
  end
end

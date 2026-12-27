# frozen_string_literal: true

require_relative "../../../code_workflow"
require_relative "../../../graph/work/repair_regions"
require_relative "../../lines"

module Plastic
  module Workflows
    module Code
      module Graph
        # Lists the ready nodes of one intent's work graph, the regions to re-plan, and each claimed node past its deadline. It moves no node.
        class Ready < CodeWorkflow
          clear_declarations

          sets :intent, :nodes, :first, :repairs, :repair_id, :repair_state

          read "find the intent" do |context|
            context[:intent] = context.retrieval.intent(context.intent_id)
          end

          gate "no intent %{intent_id} in this store", stops: :failure, pass: ->(context) { !context.intent.nil? }

          read "list the ready nodes" do |context|
            context[:nodes] = context.retrieval.ready_nodes(context.intent_id)
            context[:first] = context.nodes.first&.id
            context.nodes.each { |node| context.print(Lines.ready_node(node)) }
            context.data("nodes", node_fields(context))
          end

          read "name the regions to re-plan" do |context|
            structure = context.retrieval.structure
            context[:repairs] = Plastic::Graph::Work::RepairRegions.new(structure.nodes(context.intent_id), structure.edges(context.intent_id)).to_a
            context.repairs.each { |region| context.print(repair_line(region)) }
            context.data("repairs", context.repairs)
          end

          read "name the claims past their deadline" do |context|
            now = context.now
            overdue = context.retrieval.structure.nodes(context.intent_id).select { |node| node.overdue?(now) }
            overdue.each { |node| context.print(overdue_line(node, now)) }
            context.data("overdue", overdue.map { |node| overdue_data(node, now) })
          end

          read "name the first region" do |context|
            context[:repair_id], context[:repair_state] = context.repairs.first&.values_at("id", "state")
          end

          def self.repair_line(region)
            waiting = region["downstream"].map { |node| "#{node["id"]} #{node["title"]}" }
            tail = waiting.empty? ? "nothing waits on it" : "waiting on it: #{waiting.join(", ")}"
            "repair: #{region["id"]} #{region["title"]} is #{region["state"]}; #{tail}"
          end

          def self.overdue_line(node, now) = "overdue: #{node.id} #{node.title} claimed #{Lines.minutes(node.claimed_minutes(now))} ago, deadline #{node.deadline}"

          # A claimed node past its deadline as data for a JSON answer: who holds it, for how many minutes, and its deadline.
          def self.overdue_data(node, now)
            { "id" => node.id, "title" => node.title, "claimed_by" => node.claimed_by, "claimed_minutes" => node.claimed_minutes(now), "deadline" => node.deadline }
          end

          # The ready nodes as data for a JSON answer: the fields of each and the ids of the nodes it needs.
          def self.node_fields(context)
            needs = context.retrieval.structure.edges(context.intent_id).select { |edge| edge.kind == "needs" }.group_by(&:to)
            context.nodes.map { |node| node_data(node, needs.fetch(node.id, []).map(&:from)) }
          end

          def self.node_data(node, needs)
            node.to_h.slice(:id, :title, :kind, :criterion, :state).transform_keys(&:to_s).merge("needs" => needs)
          end

          outcome :retry, if: ->(context) { context.first.nil? && context.repair_state == "failed" }, offers: "plastic node release %{intent_id} %{repair_id}",
            because: "node %{repair_id} is failed; release it to retry it, or re-plan it and what waits on it with plastic node add"
          outcome :ask_owner, if: ->(context) { context.first.nil? && context.repair_id }, offers: "plastic node resolve %{intent_id} %{repair_id} TEXT",
            because: "node %{repair_id} is %{repair_state}; the owner answers it, then re-plan what waits on it with plastic node add if the answer changes the plan"
          outcome :nothing, if: ->(context) { context.first.nil? }, offers: nil, because: "no node is ready to claim"
          outcome :unstarted, if: ->(context) { context.intent.status == "future" }, offers: "plastic intent start %{intent_id}",
            because: "node %{first} is ready, but a node is claimed only once the intent starts"
          outcome :done, offers: "plastic node claim %{intent_id} %{first} --agent NAME", because: "node %{first} is ready"
        end
      end
    end
  end
end

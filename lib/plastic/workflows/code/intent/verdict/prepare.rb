# frozen_string_literal: true

require_relative "../verdict"
require_relative "../../../../code_workflow"
require_relative "../../../../graph/knowledge/spec"
require_relative "../../../review_round"

module Plastic
  module Workflows
    module Code
      module Intent
        class Verdict
          # Reads the intent and its judge rounds before a verdict is written: a missing or closed intent fails, a verdict
          # under the PLASTIC_AGENT name of an agent that ran a node of the intent is refused, an accept with no done
          # criterion, no node or a live node that is not done fails, every round used is the owner's step.
          class Prepare < CodeWorkflow
            summary "Checks the verdict, and for an accept the delivery behind it."
            sets :judge_problem, :criterion_problem, :node_problem, :open_nodes

            open_intent_gates "verdict"

            read "check that the judge ran no node" do |context|
              context[:judge_problem] = judge_problem(context.running_agent, context.intent_id, context.retrieval.structure)
            end

            # The agent that ran a node of the intent judges its own work when it records the verdict; a call that
            # names no agent is not checked.
            def self.judge_problem(agent, intent_id, structure)
              return nil if agent.empty? || structure.runs(intent_id).none? { |run| run.agent == agent }

              "agent #{agent} ran a node of intent #{intent_id}, and no agent judges its own work"
            end

            gate "%{judge_problem}; a separate judge agent records the verdict under its own name", stops: :refusal,
              offers: "plastic intent judge %{intent_id}", because: "no agent judges its own work",
              words: "the agent that records the verdict ran a node of the intent",
              pass: ->(context) { context.judge_problem.nil? }

            read "check the delivery behind an accept" do |context|
              delivery_problems(context).each { |key, value| context[key] = value }
            end

            def self.delivery_problems(context)
              return { criterion_problem: nil, node_problem: nil, open_nodes: "" } unless context.verdict == "accept"

              intent_id = context.intent_id
              nodes = context.retrieval.structure.nodes(intent_id).select(&:live?)
              {
                criterion_problem: ("intent #{intent_id} names no done criterion" if no_criterion?(context)),
                node_problem: ("intent #{intent_id} has no node" if nodes.empty?),
                open_nodes: nodes.reject { |node| node.state == "done" }.map(&:id).join(", ")
              }
            end

            def self.no_criterion?(context) = Plastic::Graph::Knowledge::Spec.new(context.retrieval, context.intent_id).done_criteria.empty?

            gate "%{criterion_problem}; an accept needs one", stops: :failure, offers: "plastic intent spec %{intent_id}",
              because: "the spec needs a done criterion before an accept", pass: ->(context) { context.criterion_problem.nil? }
            gate "%{node_problem}; an accept needs the work done", stops: :failure, offers: "plastic node add %{intent_id} TITLE --criterion KEY",
              because: "an accept needs a node that is done", pass: ->(context) { context.node_problem.nil? }
            gate "intent %{intent_id} has nodes that are not done: %{open_nodes}", stops: :failure, offers: "plastic graph show %{intent_id}",
              because: "an accept needs every node done", pass: ->(context) { context.open_nodes.to_s.empty? }
            criteria_coverage_gate(applies: ->(context) { context.verdict == "accept" })
            gate ReviewRound::MESSAGE, stops: :refusal, owner: true,
              pass: ->(context) { context.work.rounds_left?(context.intent_id) }

            outcome :recording, because: "the intent can take the verdict"
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/code/graph/show"

class WorkflowShowGraphTest < Plastic::TestCase
  def show(intent_id = "1") = run_workflow(Plastic::Workflows::Code::Graph::Show, intent_id:)

  def test_each_node_and_edge_is_printed
    open_intent
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    store_graphs.work.add_node(intent_id: "1", title: "Ship")
    store_graphs.work.add_edge(intent_id: "1", from: "n1", to: "n2")

    outcome, context = show

    assert_equal [:done, ["node: n1 open Build", "node: n2 open Ship", "edge: n1 to n2"]], [outcome, context.printed]
  end

  def done_node(id, findings)
    store_graphs.work.claim_node(intent_id: "1", id:, by: "s-1")
    store_graphs.work.done_node(intent_id: "1", id:, findings:)
  end

  def test_a_done_node_prints_its_findings_under_its_line
    open_intent
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    store_graphs.work.add_node(intent_id: "1", title: "Ship")
    done_node("n1", "the build test passed")

    assert_equal ["node: n1 done Build", "findings: the build test passed", "node: n2 open Ship"], show.last.printed.grep_v(/\Arun:/)
  end

  def test_each_line_after_a_line_break_in_the_findings_is_indented_by_two_spaces
    open_intent
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    done_node("n1", "first\nnext: second\r\nthird\n")

    assert_equal ["node: n1 done Build", "findings: first", "  next: second", "  third"], show.last.printed.grep_v(/\Arun:/)
  end

  def test_a_node_with_blank_findings_prints_no_findings_line
    open_intent
    store_graphs.work.add_node(intent_id: "1", title: "Build")
    done_node("n1", " ")

    assert_equal ["node: n1 done Build"], show.last.printed.grep_v(/\Arun:/)
  end

  def test_an_unknown_intent_fails_the_call
    assert_equal "no intent 9 in this store", assert_raises(Plastic::Failed) { show("9") }.message
  end
end

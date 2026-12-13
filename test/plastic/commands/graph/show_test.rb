# frozen_string_literal: true

require "json"
require_relative "../../../test_helper"
require_relative "../../../../lib/plastic/commands/graph/show"
require_relative "../../../../lib/plastic/commands/node/add"
require_relative "../../../../lib/plastic/commands/edge/add"

class GraphShowCaseTest < Plastic::TestCase
  def test_the_graph_after_a_full_pass_shows_the_done_node_the_open_node_and_the_edge
    work_graph_pass

    assert_case line("graph show 1"), code: 0, out: ["node: n1 done do the thing", "node: n2 open build it", "edge: n1 to n2"]
  end

  def test_an_intent_with_no_nodes_shows_nothing_and_offers_the_ready_list
    ran("intent new Alpha")

    assert_case line("graph show 1"), code: 0, out: ["next: plastic graph ready 1"]
  end

  def test_a_missing_intent_exits_1_and_names_it
    assert_case line("graph show 9"), code: 1, out: "", err: ["no intent 9 in this store"]
  end
end

class GraphShowTest < Plastic::TestCase
  def call(*args) = plastic("graph", "show", *args, table: Plastic::CLI::TABLE)

  def add_node(title) = plastic("node", "add", "1", title, "--criterion", "done", table: Plastic::CLI::TABLE)

  def graph_path(intent) = store_path("#{intent.dir}/graph.json")

  def test_prints_each_node_and_edge
    open_keyed_intent
    add_node("a")
    add_node("b")
    plastic("edge", "add", "1", "n1", "n2", table: Plastic::CLI::TABLE)

    result = call("1")

    assert_call result, code: 0, out: ["node: n1 open a", "node: n2 open b", "edge: n1 to n2", "next: plastic graph ready 1"], err: ""
  end

  def test_prints_each_input_path_of_a_node_on_its_own_line_under_the_node
    open_keyed_intent
    plastic("node", "add", "1", "a", "--criterion", "done", "--input", "docs/a.md", "--input", "docs/b.md", table: Plastic::CLI::TABLE)
    add_node("b")

    assert_call call("1"), code: 0, out: ["node: n1 open a", "input: docs/a.md", "input: docs/b.md", "node: n2 open b", "next: plastic graph ready 1"], err: ""
  end

  def test_a_hand_edited_graph_json_survives_the_call_and_no_row_is_added
    intent = open_keyed_intent
    add_node("a")
    File.write(graph_path(intent), '{"bogus":true}')
    before = run_count

    result = call("1")

    assert_equal '{"bogus":true}', File.read(graph_path(intent))
    assert_equal before, run_count
    assert_equal "", result.out.lines.grep(/^wrote:/).join
  end

  def run_count = store_graphs.databases.fetch(:local).row("SELECT count(*) AS n FROM command_runs").fetch("n")
end

class GraphShowFindingsTest < Plastic::TestCase
  include LifecycleHelper

  def setup
    super
    specified
    cli("intent", "approve", "1")
    cli("intent", "start", "1")
    cli("node", "add", "1", "Build", "--criterion", KEY, "--input", "docs/a.md")
    cli("node", "add", "1", "Ship", "--criterion", KEY)
    cli("edge", "add", "1", "n1", "n2")
    cli("node", "claim", "1", "n1", "--agent", "tester")
  end

  def show = cli("graph", "show", "1")

  def json = JSON.parse(cli("graph", "show", "1", "--json").out).fetch("result")

  def node_json(id, title, **fields)
    { "id" => id, "title" => title, "kind" => "work", "criterion" => KEY, "state" => "open", "claimed_by" => nil,
      "found_in" => nil, "deadline" => nil, "inputs" => [], "findings" => nil }.merge(fields.transform_keys(&:to_s))
  end

  def test_a_done_node_prints_its_findings_after_its_input_lines
    cli("node", "done", "1", "n1", "the build test passed")

    assert_call show, code: 0, err: "", out: %r{^node: n1 done Build\ninput: docs/a\.md\nfindings: the build test passed\nnode: n2 open Ship$}
  end

  def test_a_node_with_no_findings_prints_no_findings_line
    result = show

    assert_call result, code: 0, err: "", out: %r{^node: n1 claimed Build, held by delivery\ninput: docs/a\.md\nnode: n2 open Ship$}
    refute_match(/^findings:/, result.out)
  end

  def test_a_line_break_in_the_findings_goes_on_indented_by_two_spaces
    cli("node", "done", "1", "n1", "the build test passed\nnext: the ship test")

    assert_call show, code: 0, err: "", out: /^findings: the build test passed\n  next: the ship test\nnode: n2 open Ship$/
  end

  def test_a_blank_line_in_the_findings_prints_as_an_empty_line_with_no_trailing_spaces
    cli("node", "done", "1", "n1", "the build test passed\n\nnext: the ship test")

    result = show

    assert_call result, code: 0, err: "", out: /^findings: the build test passed\n\n  next: the ship test\nnode: n2 open Ship$/
    refute_match(/ +$/, result.out)
  end

  def test_json_carries_each_node_with_its_findings
    cli("node", "done", "1", "n1", "the build test passed")

    assert_equal [node_json("n1", "Build", state: "done", inputs: ["docs/a.md"], findings: "the build test passed"), node_json("n2", "Ship")],
      json.fetch("nodes")
  end

  def test_json_names_the_holder_of_a_claimed_node
    assert_equal "delivery", json.fetch("nodes").first.fetch("claimed_by")
  end

  def test_json_carries_each_need_as_an_edge_and_keeps_the_runs
    result = json

    assert_equal [{ "from" => "n1", "to" => "n2" }], result.fetch("edges")
    assert_equal ["n1"], result.fetch("runs").map { |run| run.fetch("node") }
  end

  def test_json_carries_the_node_a_node_was_found_in_and_its_deadline
    cli("node", "add", "1", "Fix", "--criterion", KEY, "--found-in", "n1", "--deadline", "30")

    assert_equal node_json("n3", "Fix", found_in: "n1", deadline: 30), json.fetch("nodes").last
  end
end

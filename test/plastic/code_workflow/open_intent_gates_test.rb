# frozen_string_literal: true

require_relative "../../test_helper"

# A future intent refuses each command that writes its Why or its How, and names the step that starts it.
class FutureIntentRefusalTest < Plastic::TestCase
  REFUSAL = "plastic: refused, intent 1 is future; start it with plastic intent start 1, or with plastic intent auto 1 for agent delivery\n"
  SPEC = "# Spec\n\n## Goal\n\nShip it.\n\n## Done criteria\n\n- [done] it is done\n\n## Open decisions\n\n## Constraints\n\n- none\n"
  REPORT = "resources/output/reports/page.html"

  def call(*args) = plastic(*args, table: Plastic::CLI::TABLE, env: { "PLASTIC_SESSION" => "s-1" })

  def count(table) = store_database.row("SELECT COUNT(*) AS n FROM #{table}").fetch("n")

  def counts = %w[rulings approvals nodes edges verdicts].to_h { |table| [table, count(table)] }

  def logged(kind) = store_database.rows("SELECT text FROM work_log WHERE kind = :kind", kind:).map { |row| row.fetch("text") }

  # Intent 1, future, with a done criterion, a report file and two nodes written before, so each command reaches its own checks.
  def setup
    super
    intent = open_intent(status: "future")
    write("#{intent.dir}/spec.md", SPEC)
    write("#{intent.dir}/#{REPORT}", "<p>page</p>\n")
    sync_up
    2.times { store_graphs.work.add_node(intent_id: "1", title: "Build", criterion: "done") }
  end

  # Whether to start, and in which mode, is the owner's call (ruling D3), so each refusal is the owner's step.
  def assert_refused(*args)
    before = counts
    result = call(*args)

    assert_equal [3, REFUSAL, before, OWNER_LINE], [result.code, result.err.lines.first, counts, result.err.lines.last]
    assert_match(/^next: plastic intent start 1$/, result.out)
  end

  def test_the_refusal_in_json_names_the_owners_step
    result = call("intent", "rule", "1", "Ship it", "--json")

    assert_equal [3, "owner"], [result.code, JSON.parse(result.out).dig("result", "error", "step")]
  end

  def test_a_ruling_is_refused
    assert_refused("intent", "rule", "1", "Ship it")
  end

  def test_writing_the_spec_is_refused_and_keeps_the_spec
    other = File.join(@home, "other.md")
    File.write(other, SPEC.sub("Ship it.", "Ship something else."))

    assert_refused("intent", "spec", "1", "--from", other)
    assert_includes retrieval.fetch("1", "spec.md").body, "Ship it."
  end

  def test_the_go_ahead_is_refused
    assert_refused("intent", "approve", "1")
  end

  def test_a_node_is_refused
    assert_refused("node", "add", "1", "Test", "--criterion", "done")
  end

  def test_an_edge_is_refused
    assert_refused("edge", "add", "1", "n1", "n2")
  end

  def test_a_report_is_refused
    assert_refused("intent", "report", "1", REPORT)
    assert_empty logged("reported")
  end

  def test_the_judge_is_refused
    assert_refused("intent", "judge", "1")
  end

  def test_a_verdict_is_refused
    assert_refused("intent", "verdict", "1", "accept", "It ships")
  end

  def test_a_grant_is_refused
    assert_refused("intent", "grant", "1", "Round two read stale records", "--owner")
    assert_empty logged("granted")
  end

  def test_a_hand_over_is_refused
    open_intent("Follow-up", status: "future")

    assert_refused("intent", "handover", "1", "2", "The rest moves on", "--owner")
    assert_empty logged("handed_over")
  end
end

# What stays open: the work of a started intent, a ruling after the go-ahead, and the What of a future intent.
class StartedIntentWorkTest < Plastic::TestCase
  def call(*args) = plastic(*args, table: Plastic::CLI::TABLE, env: { "PLASTIC_SESSION" => "s-1" })

  def test_a_parked_intent_takes_a_ruling
    open_intent(status: "parked")

    result = call("intent", "rule", "1", "Ship it")

    assert_equal [0, ""], [result.code, result.err]
    assert_includes result.out, "D1: Ship it\n"
  end

  def test_an_intent_with_its_go_ahead_takes_a_ruling
    open_keyed_intent

    result = call("intent", "rule", "1", "Ship it")

    assert_equal [0, "", true], [result.code, result.err, !structure.approval("1").nil?]
    assert_includes result.out, "D1: Ship it\n"
  end

  def test_a_future_intent_takes_a_new_what
    open_intent(status: "future")

    result = call("intent", "revise", "1", "Ship the release documents")

    assert_equal [0, "", "Ship the release documents"], [result.code, result.err, retrieval.intent("1").title]
  end

  def test_a_future_intent_takes_a_note
    open_intent(status: "future")

    result = call("intent", "note", "1", "The owner wants the docs first")

    assert_equal [0, ""], [result.code, result.err]
  end

  def test_a_future_intent_lets_an_old_node_go
    open_intent(status: "future")
    store_graphs.work.add_node(intent_id: "1", title: "Build", criterion: "done")

    result = call("node", "remove", "1", "n1")

    assert_equal [0, "", "removed"], [result.code, result.err, retrieval.node("1", "n1").state]
  end

  def test_a_future_intent_lets_an_old_edge_go
    open_intent(status: "future")
    work = store_graphs.work
    2.times { work.add_node(intent_id: "1", title: "Build", criterion: "done") }
    work.add_edge(intent_id: "1", from: "n1", to: "n2")

    result = call("edge", "remove", "1", "n1", "n2")

    assert_equal [0, "", 0], [result.code, result.err, store_database.row("SELECT COUNT(*) AS n FROM edges").fetch("n")]
  end
end

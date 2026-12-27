# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/start"
require_relative "../../../lib/plastic/hooks/stop"
require_relative "../../../lib/plastic/hooks/prompt"
require_relative "../../../lib/plastic/hooks/end"
require_relative "../../../lib/plastic/hooks/guard"

# While Plastic is paused the hooks write nothing: the start hook only says so, the guard keeps protecting, and every
# hook exits 0.
class PausedHooksTest < Plastic::TestCase
  include ConfigHomes

  CLAUDE = { "CLAUDE_CODE_SESSION_ID" => "s-1" }.freeze
  PAUSE_BLOCK = <<~TEXT
    Plastic is paused.
    plastic search TERMS reads the record of work, and the Plastic instructions page applies only to search and reading while paused.
    Carry on with your task without Plastic.
    plastic unpause turns it back on, and only the owner runs it, from a terminal.
  TEXT

  def hook(name, **event) = plastic("hook", name, input: JSON.generate(event), env: CLAUDE, table: Plastic::CLI::TABLE)

  def pause!(extra = "") = seed_config(@plastic_home, "global:\n  paused: true\n#{extra}")

  def session = store_graphs.retrieval.session("s-1")

  def messages = store_graphs.databases.fetch(:local).rows("SELECT text FROM chat_messages")

  def hold_node
    at = "2026-11-17T09:00:00Z"
    store_graphs.databases.fetch(:store).transaction do |batch|
      batch.put(:intents, { intent_id: "1", slug: "i1", title: "Intent 1", status: "in_progress" })
      batch.put(:nodes, { intent_id: "1", id: "c1", state: "claimed", claimed_by: "s-1", claimed_at: at, seen_at: at, updated_at: at })
    end
  end

  def test_the_start_hook_prints_only_the_pause_block
    pause!

    assert_call hook("start", source: "startup"), code: 0, out: PAUSE_BLOCK, err: ""
  end

  def test_the_start_hook_writes_no_session_row
    pause!
    hook("start", source: "startup")

    assert_nil session
  end

  def test_the_stop_hook_prints_nothing
    pause!

    assert_call hook("stop"), code: 0, out: "", err: ""
  end

  def test_the_stop_hook_stamps_no_turn
    hook("start", source: "startup")
    pause!
    hook("stop")

    assert_nil session.last_turn_at
  end

  def test_the_stop_hook_renews_no_claim
    hold_node
    pause!
    hook("stop")

    assert_equal "2026-11-17T09:00:00Z", store_graphs.retrieval.node("1", "c1").seen_at
  end

  def test_the_stop_hook_never_blocks_with_the_stop_gate_on_and_a_ready_node
    hold_node
    store_graphs.databases.fetch(:store).transaction { |batch| batch.put(:nodes, { intent_id: "1", id: "a", state: "open" }) }
    pause!("  runner:\n    stop_hook: true\n")

    assert_call hook("stop", stop_hook_active: false), code: 0, out: "", err: ""
  end

  def test_the_prompt_hook_records_no_message
    pause!

    assert_call hook("prompt", prompt: "hello"), code: 0, out: "", err: ""
    assert_empty messages
  end

  def test_the_end_hook_sets_no_end_time_and_releases_no_claim
    hook("start", source: "startup")
    hold_node
    pause!
    result = hook("end", reason: "clear")

    assert_equal [0, nil, "claimed"], [result.code, session.ended_at, store_graphs.retrieval.node("1", "c1").state]
  end

  def test_the_guard_still_refuses_a_write_to_a_core_file
    intent = open_intent
    pause!
    result = hook("guard", tool_name: "Write", tool_input: { file_path: store_path("#{intent.dir}/spec.md") }, cwd: Dir.pwd)

    assert_equal [0, "deny"], [result.code, JSON.parse(result.out).dig("hookSpecificOutput", "permissionDecision")]
  end
end

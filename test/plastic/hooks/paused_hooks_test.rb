# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/start"
require_relative "../../../lib/plastic/hooks/stop"
require_relative "../../../lib/plastic/hooks/prompt"
require_relative "../../../lib/plastic/hooks/end"
require_relative "../../../lib/plastic/hooks/guard"

# While Plastic is paused the hooks write nothing: the start hook only says so, every other hook does nothing at all, the guard
# included, and every hook exits 0.
class PausedHooksTest < Plastic::TestCase
  include ConfigHomes

  CLAUDE = { "CLAUDE_CODE_SESSION_ID" => "s-1" }.freeze
  CODEX = { "CODEX_THREAD_ID" => "x-1" }.freeze
  HEAD = "Plastic is paused.\nThe Plastic instructions page applies only to these commands while paused:\n"
  TAIL = "Carry on with your task without Plastic.\nplastic unpause turns it back on, and only the owner runs it, from a terminal.\n"

  # The usage of every command of the table that carries the works_when_paused mark, one per line.
  def marked_usage = Plastic::CLI::TABLE.keys.map { |name| Plastic::CLI.tool(name) }.select(&:works_when_paused?).map { |tool| "  #{tool.usage_line}" }

  def pause_block = HEAD + marked_usage.join("\n") + "\n" + TAIL

  def hook(name, **event) = plastic("hook", name, input: JSON.generate(event), env: CLAUDE, table: Plastic::CLI::TABLE)

  def codex_hook(name, **event) = plastic("hook", name, input: JSON.generate(event), env: CODEX, table: Plastic::CLI::TABLE)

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

    assert_call hook("start", source: "startup"), code: 0, out: pause_block, err: ""
  end

  def test_the_start_hook_after_a_compaction_prints_only_the_pause_block
    pause!

    assert_call hook("start", source: "compact"), code: 0, out: pause_block, err: ""
  end

  def test_the_start_note_lists_each_command_that_runs_once_per_line_with_its_usage
    pause!
    listed = hook("start", source: "startup").out.lines.grep(/\A  plastic /).map(&:chomp)

    assert_equal marked_usage, listed
    assert(listed.any? { |line| line.start_with?("  plastic search TERMS") })
  end

  def test_the_start_note_names_no_command_that_is_not_marked
    pause!
    listed = hook("start", source: "startup").out.lines.grep(/\A  plastic /).map(&:chomp)

    assert_empty listed - marked_usage
    refute_includes listed.join("\n"), "plastic intent new"
  end

  def test_the_start_hook_prints_the_same_block_under_codex
    pause!

    assert_call codex_hook("start", source: "startup"), code: 0, out: pause_block, err: ""
  end

  def test_the_stop_hook_prints_nothing_under_codex
    pause!

    assert_call codex_hook("stop"), code: 0, out: "", err: ""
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

  def test_the_guard_refuses_nothing_and_prints_nothing
    intent = open_intent
    pause!
    result = hook("guard", tool_name: "Write", tool_input: { file_path: store_path("#{intent.dir}/spec.md") }, cwd: Dir.pwd)

    assert_equal [0, "", ""], [result.code, result.out, result.err]
  end
end

# frozen_string_literal: true

require_relative "../../test_helper"
require "json"

# While Plastic is paused one gate in Command#answer refuses every command not marked works_when_paused, before the
# call touches a store, a backup or a claim.
class CommandPausedTest < Plastic::TestCase
  include ConfigHomes

  PAUSED = "global:\n  paused: true\n"
  REFUSED = ["intent new Alpha", "intent start 1", "intent rule 1 text", "node add 1 Build", "node claim 1 n1 --agent a", "node done 1 n1 text",
    "edge add 1 n1 n2", "session note hello", "project new beta /tmp/beta", "store backup purge --all", "store backup restore --latest",
    "store migration down", "store migration purge 1", "config set statusline true", "init", "uninstall", "rollback"].freeze

  def pause! = seed_config(@plastic_home, PAUSED)

  def intent_rows = store_database.row("SELECT count(*) AS n FROM intents").fetch("n")

  def test_every_sampled_refusing_command_exits_3
    pause!

    assert_equal [3], REFUSED.map { |text| line(text).code }.uniq
  end

  def test_a_refusal_says_plastic_is_paused_and_that_plastic_unpause_turns_it_on
    pause!
    result = line("intent new Alpha")

    assert_includes result.err, "Plastic is paused"
    assert_includes result.err, "plastic unpause"
  end

  def test_rollback_refuses_and_says_to_run_plastic_unpause_first_and_then_roll_back
    pause!
    result = line("rollback")

    assert_equal 3, result.code
    assert_includes result.err, "Run `plastic unpause` first, and then `plastic rollback`"
    assert_includes result.err, "carry on with the task without Plastic"
  end

  def test_a_refusal_is_not_the_owners_step_and_says_to_carry_on_without_plastic
    pause!
    err = line("node add 1 Build").err

    assert_includes err, "carry on with the task without Plastic"
    refute_includes err, OWNER_LINE.strip
  end

  def test_a_refused_command_prints_no_next_line_and_names_the_pause_in_because
    pause!
    result = line("intent new Alpha")

    assert_empty result.out.lines.grep(/\Anext:/)
    assert_includes result.out, "because: Plastic is paused"
  end

  def test_a_refused_command_writes_no_row
    pause!
    line("intent new Alpha")

    assert_equal 0, intent_rows
  end

  def test_a_refused_call_with_json_has_no_next_and_names_the_pause_in_because
    pause!
    document = JSON.parse(line("intent new Alpha --json").out)

    assert_nil document.fetch("next")
    assert_includes document.fetch("because"), "Plastic is paused"
  end

  def test_a_refused_call_with_json_says_refused_in_its_error_row
    pause!

    assert_equal "refused", JSON.parse(line("intent new Alpha --json").out).dig("result", "error", "kind")
  end

  def test_the_same_command_is_not_refused_when_the_home_never_paused
    assert_equal 0, line("intent new Alpha").code
  end

  def test_the_help_of_a_refusing_command_stays_open_while_paused
    pause!

    assert_equal 0, line("intent new --help").code
  end
end

# The open commands keep their exit code and rows while paused, and the answer drops its next: line.
class OpenCommandPausedTest < Plastic::TestCase
  include ConfigHomes

  OPEN_ROWS = ["status", "config get statusline", "project list", "store backup list", "version", "help"].freeze

  def pause! = seed_config(@plastic_home, "global:\n  paused: true\n")

  # The exit code and the lines above the closing next: and because: lines.
  def rows_of(result) = [result.code, result.out.lines.grep_v(/\A(?:next|because):/).join.strip]

  def test_an_open_command_keeps_its_exit_code_and_rows_while_paused
    open_rows = OPEN_ROWS.to_h { |text| [text, rows_of(line(text))] }
    pause!

    assert_equal open_rows, OPEN_ROWS.to_h { |text| [text, rows_of(line(text))] }
  end

  def test_an_open_command_prints_no_next_line_and_names_the_pause_in_because
    pause!
    result = line("status")

    assert_empty result.out.lines.grep(/\Anext:/)
    assert_includes result.out, "because: Plastic is paused"
  end

  def test_an_open_command_with_json_has_no_next_and_names_the_pause_in_because
    pause!
    document = JSON.parse(line("config get paused --json").out)

    assert_nil document.fetch("next")
    assert_includes document.fetch("because"), "Plastic is paused"
  end

  def test_after_the_pause_ends_the_next_line_returns
    pause!
    seed_config(@plastic_home, "global:\n  paused: false\n")

    assert_includes line("config get paused").out, "next: plastic config set paused VALUE"
  end

  def test_search_still_finds_a_recorded_passage_while_paused
    line("intent new Walrus")
    reindex
    pause!
    result = plastic("search", "Walrus", "--source-project", "global", "--json", table: Plastic::CLI::TABLE)

    assert_equal [0, "intent.md"], [result.code, JSON.parse(result.out).dig("result", "rows", 0, "path")]
  end
end

# A paused call writes no claim renewal and takes no backup, and the backup and the sync stay open.
class PausedWritesTest < Plastic::TestCase
  include BackupHomes
  include BackupTriggers
  include ConfigHomes

  Clock = Struct.new(:now)

  LATER = Clock.new(Time.new(2030, 1, 2, 9, 0, 0, "+01:00"))

  def seen_at = store_graphs.retrieval.node("1", "n1").seen_at

  def claim_for_s1
    open_intent
    store_graphs.work.activate_intent("1")
    node = store_graphs.work.add_node(intent_id: "1", title: "Build", criterion: "it works")
    store_graphs.work.claim_node(intent_id: "1", id: node.id, by: "s-1")
  end

  def paused_call(*argv) = plastic(*argv, env: SESSION, table: Plastic::CLI::TABLE, clock: LATER)

  def test_a_refused_call_renews_no_claim
    claim_for_s1
    claimed = seen_at
    seed_config(@plastic_home, "global:\n  paused: true\n")
    paused_call("node", "renew", "1", "n1")

    assert_equal claimed, seen_at
  end

  def test_an_open_call_renews_no_claim
    claim_for_s1
    claimed = seen_at
    seed_config(@plastic_home, "global:\n  paused: true\n")
    paused_call("status")

    assert_equal claimed, seen_at
  end

  def daily_home = fresh_home.tap { |home| seed_config(home, "global:\n  backup:\n    daily: true\n  paused: true\n") }

  def call(home, *argv) = plastic(*argv, env: env_for(home).merge("PLASTIC_SESSION" => "s-1"), table: Plastic::CLI::TABLE, clock: LATER)

  def test_a_refused_call_takes_no_daily_backup
    home = daily_home
    call(home, "intent", "new", "More", "--project", "alpha")

    assert_equal [[], []], %w[alpha beta].map { |slug| backup_reasons(home, slug) }
  end

  def test_an_open_call_takes_no_daily_backup
    home = daily_home
    call(home, "status")

    assert_equal [[], []], %w[alpha beta].map { |slug| backup_reasons(home, slug) }
  end

  def test_store_backup_create_still_runs_while_paused
    home = daily_home
    result = call(home, "store", "backup", "--project", "alpha")

    assert_equal [0, 1], [result.code, folder_names(home).size]
  end

  def test_store_sync_up_and_down_still_run_while_paused
    codes = %w[up down].map { |way| call(daily_home, "store", "sync", way, "--project", "alpha").code }

    assert_equal [0, 0], codes
  end
end

# frozen_string_literal: true

require_relative "../test_helper"
require_relative "../../lib/plastic/pause"

# The one reader of the paused setting: it is off for a home that never paused, and the setting is the same row
# that plastic config set paused writes.
class PauseTest < Plastic::TestCase
  include ConfigHomes

  def pause = Plastic::Pause.new(Plastic::Wiring.config(@plastic_home))

  def test_a_home_that_never_paused_reads_as_not_paused
    refute_predicate pause, :on?
  end

  def test_config_get_prints_paused_false_for_a_home_that_never_paused
    assert_case plastic("config", "get", "paused", table: Plastic::CLI::TABLE), code: 0, out: ["paused false"]
  end

  def test_a_command_that_a_pause_refuses_runs_when_the_home_never_paused
    assert_case line("session note hello"), code: 0, out: ["note: hello"]
  end

  def test_the_setting_row_reads_as_paused
    seed_config(@plastic_home, "global:\n  paused: true\n")

    assert_predicate pause, :on?
  end

  def test_set_writes_the_setting_that_config_get_prints
    pause.set(true)

    assert_case plastic("config", "get", "paused", table: Plastic::CLI::TABLE), code: 0, out: ["paused true"]
  end

  def test_set_false_turns_the_pause_off
    pause.set(true)
    pause.set(false)

    refute_predicate pause, :on?
  end

  def test_on_reads_a_home_with_no_settings_database_as_not_paused
    refute_predicate Plastic::Pause.new(Plastic::Wiring.config(File.join(@home, "nowhere"))), :on?
  end
end

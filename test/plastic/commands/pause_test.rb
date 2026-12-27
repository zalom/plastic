# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/commands/pause"

# plastic pause turns the pause on, runs again cleanly, and offers no next command.
class PauseCommandTest < Plastic::TestCase
  def pause = plastic("pause", table: Plastic::CLI::TABLE)

  def paused? = Plastic::Pause.new(Plastic::Wiring.config(@plastic_home)).on?

  def test_pause_sets_paused_true_and_says_so
    assert_case pause, code: 0, out: ["paused: true", "because: Plastic is paused"]
    assert_predicate self, :paused?
  end

  def test_pause_offers_no_next_command
    refute_includes pause.out, "next:"
  end

  def test_pause_again_exits_0_and_stays_paused
    pause

    assert_case pause, code: 0, out: ["paused: true"]
    assert_predicate self, :paused?
  end

  def test_pause_names_the_setting_in_config_get
    pause

    assert_case plastic("config", "get", "paused", table: Plastic::CLI::TABLE), code: 0, out: ["paused true"]
  end
end

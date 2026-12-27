# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/commands/unpause"

# plastic unpause turns the pause off, runs again cleanly, and runs while paused.
class UnpauseCommandTest < Plastic::TestCase
  def paused? = Plastic::Pause.new(Plastic::Wiring.config(@plastic_home)).on?

  def run_command(word) = plastic(word, table: Plastic::CLI::TABLE)

  def test_unpause_runs_while_paused_and_sets_paused_false
    run_command("pause")

    assert_case run_command("unpause"), code: 0, out: ["paused: false"]
    refute_predicate self, :paused?
  end

  def test_unpause_offers_plastic_next_again
    run_command("pause")

    assert_includes run_command("unpause").out, "next: plastic next"
  end

  def test_unpause_again_exits_0_and_stays_unpaused
    run_command("unpause")

    assert_case run_command("unpause"), code: 0, out: ["paused: false"]
    refute_predicate self, :paused?
  end

  def test_unpause_on_a_home_that_never_paused_exits_0
    assert_equal 0, run_command("unpause").code
  end
end

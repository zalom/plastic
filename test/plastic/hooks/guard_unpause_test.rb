# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/guard"

# PreToolUse: only the owner unpauses Plastic, from a terminal, so the guard refuses an agent's shell call that runs
# plastic unpause and lets plastic pause and every other call pass.
class GuardUnpauseTest < Plastic::TestCase
  def bash(command) = plastic("hook", "guard", input: JSON.generate(tool_name: "Bash", tool_input: { command: }, cwd: Dir.pwd), table: Plastic::CLI::TABLE)

  def decision(command) = JSON.parse(bash(command).out.then { |out| out.empty? ? "{}" : out }).dig("hookSpecificOutput", "permissionDecision")

  def test_a_call_that_runs_plastic_unpause_is_denied
    assert_equal "deny", decision("plastic unpause")
  end

  def test_the_denial_says_only_the_owner_unpauses_from_a_terminal
    reason = JSON.parse(bash("plastic unpause").out).dig("hookSpecificOutput", "permissionDecisionReason")

    assert_includes reason, "only the owner"
    assert_includes reason, "terminal"
  end

  def test_unpause_with_options_or_a_path_or_after_another_command_is_denied
    commands = ["plastic --project plastic unpause", "ruby exe/plastic unpause", "cd /tmp && plastic unpause --json", "PLASTIC_AGENT=a plastic unpause"]

    assert_equal ["deny"], commands.map { |command| decision(command) }.uniq
  end

  def test_a_call_that_runs_plastic_pause_is_allowed
    assert_nil decision("plastic pause")
  end

  def test_a_call_that_only_names_the_word_unpause_is_allowed
    assert_equal [nil], ["plastic search unpause", "echo unpause", "git log --grep unpause"].map { |command| decision(command) }.uniq
  end

  def test_the_hook_exits_0_when_it_denies
    assert_equal 0, bash("plastic unpause").code
  end
end

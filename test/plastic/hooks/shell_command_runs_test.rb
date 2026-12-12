# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_command"

# What one simple command runs or may run: the command after a wrapper, the commands find and ssh run from their own
# words, a verb the words do not show, and the word after a flag that gives a script.
class ShellCommandRunsTest < Minitest::Test
  def command(line) = Plastic::Hooks::ShellCommand.new(line.split)

  def test_a_wrapper_and_its_options_and_operands_are_skipped
    ["timeout -s KILL 5 rm a", "xargs -n 1 rm a", "busybox rm a", "nice -n 5 rm a", "/usr/bin/sudo -u root rm a",
      "env -i -u X rm a", "stdbuf -o L rm a", "command rm a"].each do |line|
      assert_equal %w[rm a], command(line).words, line
    end
  end

  def test_find_runs_each_exec_up_to_its_end_and_ssh_runs_its_command
    assert_equal [%w[rm {}], %w[cat {}]], command("find . -exec rm {} ; -okdir cat {} + -print").runs
    assert_equal [["sh", "-c", "rm a b"]], command("ssh -p 22 -i key host rm a b").runs
    ["ls a", "ssh -p 22 host"].each { |line| assert_empty command(line).runs, line }
  end

  def test_a_verb_the_words_do_not_show_writes_each_argument_and_a_home_folder_is_shown
    assert_equal %w[a b], command("$X -f a b").written
    assert_equal %w[a], command("${TOOL:-rm} a").written
    assert_empty command("$HOME/bin/tool a").written
  end

  def test_the_word_after_a_script_flag_is_a_script_in_the_language_of_the_verb
    { "ruby -e x" => %w[x], "ruby -wc a.rb" => [], "ruby -rtime -e x" => %w[x], "ruby -0pe x" => %w[x],
      "python3 -c x" => %w[x], "node -p x" => %w[x], "sed -e x" => %w[x], "perl -E x" => %w[x],
      "bash -c x" => %w[x], "osascript -e x" => %w[x] }.each do |line, scripts|
      assert_equal scripts, command(line).scripts_after_flags, line
    end
  end
end

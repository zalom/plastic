# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_options"

# The words after a shell, read as the shell reads them: a script given as a word, a script on standard input, or a
# program file, and the words the script gets as $0 and on.
class ShellOptionsTest < Minitest::Test
  def options(*words) = Plastic::Hooks::ShellOptions.new(words)

  def test_c_takes_the_first_operand_as_the_script_after_any_flags_and_a_double_dash
    [%w[-c x a], %w[-sc x a], %w[-c -- x a], %w[-l -c x a], %w[+x -c x a], %w[-e -c x a], %w[--command x a],
      %w[--command=x a]].each do |words|
      assert_equal ["x", ["a"]], [options(*words).script, options(*words).parameters("bash")], words.join(" ")
    end
  end

  def test_s_or_no_operand_reads_the_script_on_standard_input_with_the_shell_as_its_name
    assert_equal [nil, true, nil], [options("-s", "a").script, options("-s", "a").stdin?, options("-s", "a").file]
    assert_equal %w[bash a b], options("-s", "a", "b").parameters("bash")
    assert_equal %w[bash], options.parameters("bash")
  end

  def test_the_first_operand_after_the_options_is_a_program_file
    [%w[f.sh a], %w[- f.sh a], %w[-- f.sh a], %w[-o errexit f.sh a], %w[--rcfile r f.sh a]].each do |words|
      assert_equal ["f.sh", %w[f.sh a]], [options(*words).file, options(*words).parameters("bash")], words.join(" ")
    end
  end

  def test_a_word_after_the_program_file_is_an_operand_and_dev_stdin_reads_standard_input
    assert_nil options("f.sh", "-c", "x").script
    assert_equal [true, nil], [options("/dev/stdin", "a").stdin?, options("/dev/stdin", "a").file]
  end

  def test_a_device_path_of_standard_input_reads_standard_input
    %w[/dev/fd/0 /dev/fd/3 /proc/self/fd/0].each do |path|
      assert_equal [true, nil], [options(path, "a").stdin?, options(path, "a").file], path
    end
    assert_equal "/dev/fd/x", options("/dev/fd/x").file
  end
end

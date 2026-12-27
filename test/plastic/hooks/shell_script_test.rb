# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_command"
require_relative "../../../lib/plastic/hooks/shell_lexer"
require_relative "../../../lib/plastic/hooks/shell_script"

# The scripts an interpreter command runs, and what a script that writes may write.
class ShellScriptTest < Minitest::Test
  Redirect = Plastic::Hooks::ShellLexer::Redirect
  SUBSTITUTED = Plastic::Hooks::ShellLexer::SUBSTITUTED
  PROCESS = Plastic::Hooks::ShellLexer::PROCESS

  def script(words, redirects: [], stdin: nil)
    redirects = redirects.map { |op, target, body| Redirect.new(op:, target:, body:, inner: [], substituted: []) }
    Plastic::Hooks::ShellScript.new(Plastic::Hooks::ShellCommand.new(words, redirects), stdin)
  end

  def test_an_inline_flag_gives_the_script
    [%w[ruby -e A], %w[ruby -ne A /dev/null], %w[python3 -Ic A], %w[node --eval A], %w[perl -E A], %w[/usr/bin/python3.12 -c A]].each do |words|
      assert_equal ["A"], script(words).texts, words.join(" ")
    end
  end

  def test_standard_input_gives_the_script_when_no_program_file_is_named
    assert_equal ["A\n"], script(%w[ruby], redirects: [["<<", "EOF", "A\n"]]).texts
    assert_equal ["A\n"], script(%w[ruby], redirects: [["<<<", "A", "A\n"]]).texts
    assert_equal ["A"], script(%w[python3 -], stdin: "A").texts
  end

  def test_a_program_file_or_an_input_file_gives_no_script
    assert_empty script(%w[ruby tool.rb spec.md], stdin: "A").texts
    assert_empty script(%w[ruby], redirects: [["<", "tool.rb"]], stdin: "A").texts
    assert_empty script(%w[cat], stdin: "A").texts
  end

  def test_a_shell_script_is_read_as_shell
    assert_predicate script(%w[bash -lc A]), :shell?
    refute_predicate script(%w[ruby -e A]), :shell?
    assert_equal ["A"], script(%w[sh], stdin: "A").texts
  end

  def test_the_words_after_a_shell_script_are_its_positional_parameters
    assert_equal({ "0" => ["_"], "1" => ["a"], "2" => ["b"], "@" => %w[a b], "*" => %w[a b] }, script(%w[sh -c A _ a b]).positional)
    assert_empty script(%w[sh -c A]).positional
  end

  def test_eval_runs_its_words_in_the_shell_itself
    assert_equal ["echo x > a"], script(["eval", "echo", "x", ">", "a"]).texts
    assert_predicate script(%w[eval A]), :current?
    refute_predicate script(%w[sh -c A]), :current?
  end

  def test_source_runs_its_standard_input_in_the_shell_itself_but_not_a_file
    assert_equal ["A\n"], script(%w[. /dev/stdin], redirects: [["<<<", "A", "A\n"]]).texts
    assert_predicate script(%w[source /dev/stdin]), :current?
    assert_empty script(%w[source env.sh], stdin: "A").texts
  end

  def test_awk_runs_its_first_argument_unless_it_reads_a_program_file
    assert_equal ["{print}"], script(["awk", "--posix", "-F", ",", "-v", "x=1", "{print}", "data.csv"]).texts
    assert_empty script(%w[awk -f prog.awk data.csv]).texts
  end

  def test_a_writing_script_writes_its_paths_and_arguments
    assert_equal ["/s/a.md", "b.md"], script(["ruby", "-e", %(File.write("/s/a.md", "1")), "b.md"]).written
  end

  def test_a_reading_script_writes_nothing
    assert_empty script(["ruby", "-e", %(puts File.read("/s/a.md")), "b.md"]).written
  end

  def test_awk_writes_the_files_its_program_prints_to_but_not_its_input
    assert_equal ["/s/out.md"], script(["awk", %({print > "/s/out.md"}), "/s/in.md"]).written
    assert_empty script(["awk", "$3 >= 480 {print}", "/s/in.md"]).written
  end

  def test_a_shell_with_s_reads_its_script_on_standard_input_and_takes_its_operands_as_arguments
    assert_equal ["A\n"], script(%w[bash -s -- a], redirects: [["<<", "EOF", "A\n"]]).texts
    assert_equal ["A"], script(%w[sh -xs a b], stdin: "A").texts
    assert_equal({ "0" => ["bash"], "1" => ["a"], "@" => ["a"], "*" => ["a"] }, script(%w[bash -s a]).positional)
  end

  def test_a_double_dash_or_another_flag_after_c_comes_before_the_script
    [%w[sh -c -- A _ a], %w[bash -c -x A _ a], %w[bash -cx A _ a], %w[bash -o pipefail -c A _ a], %w[bash --norc -c -- A _ a],
      %w[ksh -ec A _ a]].each do |words|
      assert_equal [["A"], ["a"]], [script(words).texts, script(words).positional["1"]], words.join(" ")
    end
  end

  def test_a_shell_given_a_program_file_reads_no_script
    assert_empty script(%w[bash tool.sh a], redirects: [["<<<", "A", "A\n"]]).texts
    assert_empty script(%w[bash -e tool.sh], stdin: "A").texts
  end

  def test_a_script_that_holds_a_substitution_its_words_do_not_show_is_unread
    [script(["bash", "-c", "cd #{SUBSTITUTED} && ls"]), script(["eval", SUBSTITUTED]),
      script(["ruby"], redirects: [["<<<", SUBSTITUTED, "#{SUBSTITUTED}\n"]])].each do |given|
      assert_predicate given, :unread?
    end
  end

  def test_a_script_that_a_process_substitution_gives_is_unread
    [script(["source", PROCESS]), script(["bash", PROCESS]), script(["bash"], redirects: [["<", PROCESS]]),
      script(["ruby"], redirects: [["<", PROCESS]]), script(["bash"], stdin: PROCESS)].each do |given|
      assert_predicate given, :unread?
    end
  end

  def test_a_script_with_no_substitution_in_it_is_read
    [script(["bash", "-c", "rm a"]), script(["bash", "#{SUBSTITUTED}/tool.sh"]),
      script(["ruby"], redirects: [["<<", "RUBY", "puts \"$()\"\n"]]), script(["ruby", "-wc", SUBSTITUTED]),
      script(["awk", "-f", "a.awk"], redirects: [["<", PROCESS]]), script(["eval", "diff", PROCESS, PROCESS]), script(["bash"])].each do |given|
      refute_predicate given, :unread?
    end
  end

  def test_a_shell_given_dev_stdin_reads_its_script_there
    assert_equal ["A\n"], script(%w[bash /dev/stdin], redirects: [["<<<", "A", "A\n"]]).texts
  end
end

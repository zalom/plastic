# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_command"
require_relative "../../../lib/plastic/hooks/shell_lexer"
require_relative "../../../lib/plastic/hooks/shell_script"

# The scripts an interpreter command runs, and what a script that writes may write.
class ShellScriptTest < Minitest::Test
  Redirect = Plastic::Hooks::ShellLexer::Redirect

  def script(words, redirects: [], stdin: nil)
    redirects = redirects.map { |op, target, body| Redirect.new(op:, target:, body:) }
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
end

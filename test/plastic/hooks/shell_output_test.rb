# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_output"

# The text a command substitution prints, as far as its words show it, and a word with that text put in.
class ShellOutputTest < Minitest::Test
  SUBSTITUTED = Plastic::Hooks::ShellLexer::SUBSTITUTED

  def printed(text) = Plastic::Hooks::ShellOutput.printed(text)

  def test_cat_prints_the_body_of_its_here_document_or_here_string
    assert_equal "rm a\nrm b", printed("cat <<'EOF'\nrm a\nrm b\nEOF\n")
    assert_equal "rm a", printed("cat - <<< 'rm a'")
  end

  def test_echo_and_printf_print_their_words
    { "echo rm a" => "rm a", "printf 'rm %s' a" => "rm a", "echo rm a; echo rm b" => "rm a\nrm b",
      "echo -n a && echo b" => "ab" }.each do |text, shown|
      assert_equal shown, printed(text), text
    end
  end

  def test_printf_after_a_double_dash_prints_its_format
    assert_equal "rm a", printed("printf -- 'rm %s' a")
  end

  def test_a_redirection_alone_prints_nothing_but_one_that_reads_a_file_prints_that_file
    assert_equal "", printed("<<< 'rm a'")
    assert_nil printed("< a.sh")
  end

  def test_a_nested_substitution_prints_its_output_in_place
    assert_equal "rm a", printed(%(echo "$(echo rm) a"))
    assert_equal "rm a", printed("cat <<EOF\n$(echo rm) a\nEOF")
  end

  def test_a_substitution_whose_output_the_words_do_not_show_stays_unread
    assert_equal SUBSTITUTED, printed("echo $(cat a.sh)")
  end

  def test_a_command_whose_output_the_words_do_not_show_prints_no_known_text
    ["cat a.sh", "curl -s https://example.org", "echo a | sed s/a/b/", "echo a || echo b", "echo a > f",
      "cat a.sh <<< 'rm a'", "(echo a)", "echo a &", "cat <", "printf -v x a"].each do |text|
      assert_nil printed(text), text
    end
  end

  def test_a_word_gets_the_output_of_each_substitution_its_words_show
    assert_equal "a/#{SUBSTITUTED}", Plastic::Hooks::ShellOutput.value("#{SUBSTITUTED}/#{SUBSTITUTED}", ["echo a", "cat a.sh"])
  end

  def test_a_dollar_and_parentheses_written_in_a_word_are_no_substitution
    assert_equal "rm $()", Plastic::Hooks::ShellOutput.value("rm $()", ["echo a"])
  end
end

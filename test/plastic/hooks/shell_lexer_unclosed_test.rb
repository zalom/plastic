# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_lexer"

# A quote or a backquote that a shell text never closes hides what follows it, so the lexer marks its word.
class ShellLexerUnclosedTest < Minitest::Test
  Word = Plastic::Hooks::ShellLexer::Word
  UNCLOSED = Plastic::Hooks::ShellLexer::UNCLOSED

  def texts(line) = Plastic::Hooks::ShellLexer.tokens(line).grep(Word).map(&:text)

  def test_a_quote_or_a_backquote_never_closed_leaves_its_mark_in_the_word
    ["echo it's", %(echo "a), "echo $'a", "echo `a"].each do |line|
      assert_includes texts(line).last, UNCLOSED, line
    end
    ["echo it\\'s", %(echo 'a' "b" $'c\\'' `d`)].each { |line| refute_includes texts(line).join, UNCLOSED, line }
  end

  def test_a_script_with_a_quote_never_closed_is_unclosed
    assert Plastic::Hooks::ShellLexer.unclosed?("echo it's\nrm a")
    refute Plastic::Hooks::ShellLexer.unclosed?(%(echo "it's"))
  end
end

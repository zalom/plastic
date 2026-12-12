# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_lexer"

# The pieces of one shell word, as the lexer that includes ShellPieces reads them: quotes and escapes removed, an
# expansion kept as written, and a substitution kept as its text with a marked placeholder in the word.
class ShellPiecesTest < Minitest::Test
  SUBSTITUTED = Plastic::Hooks::ShellPieces::SUBSTITUTED
  ARITHMETIC = Plastic::Hooks::ShellPieces::ARITHMETIC

  def word(line) = Plastic::Hooks::ShellLexer.tokens(line).first

  def test_quotes_and_escapes_are_removed_and_an_expansion_stays_as_written
    { %('a b'"c"\\ d) => "a bc d", "$'ab'" => "ab", %("${D:-x}"/$E) => "${D:-x}/$E" }.each do |line, text|
      assert_equal text, word(line).text, line
    end
  end

  def test_a_dollar_quote_with_an_escape_holds_the_marked_placeholder_of_text_the_guard_cannot_read
    found = word("$'a\\nb'")

    assert_equal "anb#{SUBSTITUTED}", found.text
    assert_equal 1, found.substituted.size
  end

  def test_a_substitution_stands_in_the_word_as_a_marked_placeholder
    found = word(%(a"$(echo b)"`echo c`$((1 + 2))))

    assert_equal "a#{SUBSTITUTED}#{SUBSTITUTED}#{ARITHMETIC}", found.text
    assert_equal ["echo b", "echo c"], found.substituted
  end

  def test_only_an_expansion_outside_quotes_splits_the_word
    assert_equal [true, true, false, false], ["$X", "$(echo a)", %("$X"), "a"].map { |line| word(line).split }
  end
end

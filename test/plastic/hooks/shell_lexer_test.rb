# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_lexer"

# A shell command line read as the shell reads it: words with their quotes removed, operators, redirections and
# here-document bodies.
class ShellLexerTest < Minitest::Test
  Word = Plastic::Hooks::ShellLexer::Word
  Redirect = Plastic::Hooks::ShellLexer::Redirect
  SUBSTITUTED = Plastic::Hooks::ShellLexer::SUBSTITUTED
  UNCLOSED = Plastic::Hooks::ShellLexer::UNCLOSED

  def tokens(line) = Plastic::Hooks::ShellLexer.tokens(line)

  def texts(line) = tokens(line).map { |token| token.is_a?(Word) ? token.text : token }

  def redirects(line) = tokens(line).grep(Redirect)

  def test_quotes_and_escapes_are_removed_from_a_word
    assert_equal ["echo", "a b", "c d", "e f", "g"], texts(%(echo 'a b' "c d" e\\ f g))
  end

  def test_an_operator_inside_quotes_stays_in_its_word
    assert_equal ["grep", "a;b|c>d(e)&", "f"], texts("grep 'a;b|c>d(e)&' f")
    assert_equal ["a", ";", "b", "|", "c", "&&", "d", "(", "e", ")"], texts("a; b | c && d (e)")
  end

  def test_a_redirection_names_its_operator_and_target
    found = redirects("cmd 2>/dev/null >> out &> both >&2 >| forced")

    assert_equal [">", ">>", "&>", ">&", ">|"], found.map(&:op)
    assert_equal ["/dev/null", "out", "both", "2", "forced"], found.map { |redirect| redirect.target.text }
  end

  def test_a_here_document_body_is_kept_on_its_redirection_and_is_not_read_as_commands
    line = "cat <<'EOF' > out\nrm spec.md\nEOF\necho done"

    assert_equal ["cat", "\n", "echo", "done"], texts(line).reject { |token| token.is_a?(Redirect) }
    assert_equal "rm spec.md\n", redirects(line).first.body
  end

  def test_a_here_document_with_a_dash_ends_on_an_indented_delimiter
    assert_equal "\trm spec.md\n", redirects("cat <<-EOF\n\trm spec.md\n\tEOF\nls").first.body
  end

  def test_a_here_document_with_no_end_runs_to_the_end_of_the_line
    assert_equal "rm spec.md", redirects("ruby <<EOF\nrm spec.md").first.body
  end

  def test_a_here_string_gives_its_word_as_the_body
    assert_equal "puts 1\n", redirects("ruby <<< 'puts 1'").first.body
  end

  def test_a_redirection_with_no_word_has_no_target
    assert_equal [Redirect.new(op: "<<<", target: nil, body: "\n", inner: [], substituted: []), Redirect.new(op: ">", target: nil, body: nil, inner: [], substituted: [])],
      redirects("cat <<<; echo >")
    assert_equal "x\n", redirects("cat <<\nx\n").first.body
  end

  def test_a_command_substitution_stands_in_its_word_and_keeps_its_text
    word = tokens(%(R="$(cd .. && pwd)"/x)).first

    assert_equal "R=#{SUBSTITUTED}/x", word.text
    assert_equal ["cd .. && pwd"], word.inner
  end

  def test_a_backquoted_substitution_keeps_its_text
    assert_equal ["date +%s"], tokens("echo `date +%s`").last.inner
  end

  def test_a_process_substitution_is_a_word_of_its_own
    assert_equal ["tee spec.md"], tokens("echo x > >(tee spec.md)").last.inner
  end

  def test_an_arithmetic_expansion_keeps_only_its_command_substitutions
    assert_equal [[], []], tokens("echo $((1 > 2))").map(&:inner)
    assert_equal ["rm a; echo 1"], tokens("echo $(( $(rm a; echo 1) + 1 ))").last.inner
  end

  def test_a_parameter_expansion_keeps_its_command_substitutions
    assert_equal ["rm a"], tokens("echo ${X:-$(rm a)}").last.inner
    assert_equal "${X:-#{SUBSTITUTED}}", tokens("echo ${X:-$(rm a)}").last.text
    assert_empty tokens("echo ${X:-a}").last.inner
  end

  def test_an_unquoted_here_document_body_keeps_its_command_substitutions
    assert_equal ["rm a", "rm b"], redirects("cat <<EOF\n$(rm a)\n`rm b`\nEOF").first.inner
    assert_empty redirects("cat <<'EOF'\n$(rm a)\n`rm b`\nEOF").first.inner
  end

  def test_a_comment_ends_the_line_but_a_hash_inside_a_word_does_not
    assert_equal %w[echo a#b], texts("echo a#b # rm spec.md")
  end

  def test_a_backslash_newline_joins_two_lines
    assert_equal %w[rm spec.md], texts("rm \\\nspec.md")
  end

  def test_a_variable_stays_in_its_word
    assert_equal ["echo", "$D/a", "${D}/b"], texts(%(echo "$D/a" ${D}/b))
  end

  def test_a_quote_or_a_parenthesis_in_a_here_document_inside_a_substitution_stays_in_its_body
    line = %|echo "$(cat <<'EOF'\nit's "a) b\nEOF\n)" > out; rm f|

    assert_equal ["cat <<'EOF'\nit's \"a) b\nEOF\n"], tokens(line)[1].inner
    assert_equal ["echo", SUBSTITUTED, ";", "rm", "f"], texts(line).grep_v(Redirect)
    assert_equal "out", redirects(line).first.target.text
  end

  def test_a_substitution_with_no_closing_parenthesis_runs_to_the_end_of_the_line
    assert_equal ["echo a; rm f"], tokens('echo "$(echo a; rm f').last.inner
  end

  def test_a_comment_inside_a_substitution_ends_at_its_line
    assert_equal ["echo a # it's\n"], tokens("x=$(echo a # it's\n) y").first.inner
  end

  def test_a_here_document_delimiter_right_before_the_closing_parenthesis_ends_the_body
    line = "x=$(cat <<EOF\na)b\nEOF); rm f"

    assert_equal ["cat <<EOF\na)b\nEOF"], tokens(line).first.inner
    assert_equal ["x=#{SUBSTITUTED}", ";", "rm", "f"], texts(line)
  end

  def test_a_word_keeps_the_texts_of_the_substitutions_whose_output_stands_in_it
    found = tokens(%(echo "$(echo a)"`echo b` ${X:-$(echo c)} $(( $(echo 1) + 1 )) <(echo d)))

    assert_equal [[], ["echo a", "echo b"], ["echo c"], [], []], found.map(&:substituted)
  end

  def test_a_here_string_and_an_unquoted_here_document_keep_their_substitutions
    heredoc = redirects("cat <<EOF\n$x $(echo a)\nEOF").first

    assert_equal ["echo a"], redirects(%(cat <<< "$(echo a)")).first.substituted
    assert_equal ["$x #{SUBSTITUTED}\n", ["echo a"]], [heredoc.body, heredoc.substituted]
    assert_empty redirects("cat <<'EOF'\n$(echo a)\nEOF").first.substituted
  end

  def test_a_dollar_and_parentheses_written_in_quotes_stay_as_written
    assert_equal ["echo", "$()", "$()"], texts(%(echo '$()' "\\$()"))
  end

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

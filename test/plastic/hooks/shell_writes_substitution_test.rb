# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_writes"

# The paths a shell command line writes through a command substitution: the commands inside one, a word or a script
# that one prints, and a script that holds the output of one the words do not show, which is unread.
class ShellWritesSubstitutionTest < Minitest::Test
  SUBSTITUTED = Plastic::Hooks::ShellLexer::SUBSTITUTED
  PROCESS = Plastic::Hooks::ShellLexer::PROCESS

  def paths(line) = Plastic::Hooks::ShellWrites.paths(line)

  def unread(line) = Plastic::Hooks::ShellWrites.new.read(line).unread

  def test_a_folder_from_a_command_substitution_is_unknown
    assert_empty paths(%(R="$(cd .. && pwd)"; cd "$R" && rm spec.md))
    assert_equal ["/s/spec.md"], paths(%(R="$(cd .. && pwd)"; cd "$R" && rm /s/spec.md))
  end

  def test_a_command_inside_a_substitution_is_read
    assert_equal ["/s/spec.md"], paths("x=$(rm /s/spec.md)")
    assert_empty paths("x=$(cat /s/spec.md)")
  end

  def test_a_command_substitution_in_an_unquoted_here_document_body_is_read
    assert_equal ["/s/a.md", "/s/b.md"], paths("cat <<EOF\n$(rm /s/a.md)\n`rm /s/b.md`\nEOF")
    assert_empty paths("cat <<'EOF'\n$(rm /s/a.md)\n`rm /s/b.md`\nEOF")
  end

  def test_a_command_substitution_in_a_parameter_or_an_arithmetic_expansion_is_read
    assert_equal ["/s/a.md", "/s/b.md"], paths("echo ${NOPE:-$(rm /s/a.md)} $(( $(rm /s/b.md; echo 1) + 1 ))")
    assert_empty paths("echo ${NOPE:-$(cat /s/a.md)} $(( $(cat /s/b.md) + 1 ))")
  end

  def test_a_script_that_a_substitution_prints_is_read
    [%(bash -c "$(cat <<'EOF'\nrm /s/spec.md\nEOF\n)"), %(sh -c "`echo rm /s/spec.md`"), %(eval "$(printf 'rm %s' /s/spec.md)"),
      %(S="$(cat <<< 'rm /s/spec.md')"; bash -c "$S"), %(ruby -e "$(echo 'File.write(%q(/s/spec.md), 1)')"),
      %(bash <<< "$(echo "$(echo rm) /s/spec.md")")].each do |line|
      assert_equal ["/s/spec.md"], paths(line), line
    end
    assert_empty paths(%(bash -c "$(cat <<'EOF'\ncat /s/spec.md\nEOF\n)"))
  end

  def test_a_word_that_a_substitution_prints_is_read_where_it_stands
    assert_equal ["/s/spec.md"], paths(%(rm "$(echo /s/spec.md)"))
    assert_equal ["/s/spec.md"], paths(%($(echo rm) /s/spec.md))
    assert_empty paths(%(git commit -m "$(cat <<'EOF'\nrm /s/spec.md\nEOF\n)"))
  end

  def test_a_script_that_holds_a_substitution_its_words_do_not_show_is_unread
    assert_equal [SUBSTITUTED], unread(%(eval "$(ssh-agent -s)"))
    assert_equal ["cd #{SUBSTITUTED} && ls"], unread(%(bash -c "cd $(git rev-parse --show-toplevel) && ls"))
    assert_equal ["#{SUBSTITUTED}\n"], unread("bash -s <<EOF\n$(cat a.sh)\nEOF")
  end

  def test_a_variable_or_a_pipe_that_carries_a_substitution_into_a_script_is_unread
    assert_equal [SUBSTITUTED], unread(%(X="$(cat a.sh)"; sh -c "$X"))
    assert_equal [SUBSTITUTED], unread(%(echo "$(cat a.sh)" | sh))
    assert_equal [SUBSTITUTED], unread(%(bash -c "$(< a.sh)"))
  end

  def test_a_process_substitution_that_gives_a_script_is_unread
    ["bash < <(cat a.sh)", "bash -s < <(cat a.sh)", "cat <(cat a.sh) | bash", "source <(cat a.sh)"].each do |line|
      assert_equal [PROCESS], unread(line), line
    end
  end

  def test_a_substitution_outside_a_script_leaves_the_line_read
    [%(X="$(cat a.sh)"; echo "$X"), %(bash "$(pwd)/tool.sh"), %(bash -c 'echo $(date)'), "bash <<'EOF'\necho $(date)\nEOF"].each do |line|
      assert_empty unread(line), line
    end
  end
end

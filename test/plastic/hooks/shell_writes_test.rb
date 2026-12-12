# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_writes"

# The paths a shell command line writes. Each form has a line the guard must catch and one it must leave alone.
class ShellWritesTest < Minitest::Test
  def paths(line) = Plastic::Hooks::ShellWrites.paths(line)

  def test_a_cd_word_is_no_path
    assert_empty paths("cd /s/store && ls")
    assert_equal ["/s/store/spec.md"], paths("cd /s/store && touch spec.md")
  end

  def test_a_quoted_operator_is_no_redirection
    assert_empty paths("awk '$3 >= 480' /s/a.md; grep -o '[^<>]*' /s/a.md | sed 's/;/|/'")
    assert_equal ["/s/a.md"], paths("echo '>' > /s/a.md")
  end

  def test_a_here_document_given_to_a_read_is_no_command
    assert_empty paths("cat <<'EOF'\nrm /s/spec.md\nEOF")
    assert_equal ["/s/spec.md"], paths("bash <<'EOF'\nrm /s/spec.md\nEOF")
  end

  def test_an_assigned_variable_is_expanded_where_it_is_written
    assert_equal ["/s/resources/tmp/a.md"], paths("R=/s/resources/tmp; echo x > $R/a.md")
    assert_equal ["/s/spec.md"], paths(%(D=/s; E="${D}/spec.md"; rm "$E"))
  end

  def test_a_redirection_with_no_word_writes_nothing
    assert_empty paths("echo x >; cat <<<")
    assert_equal ["/s/a.md"], paths("echo x >; echo y > /s/a.md")
  end

  def test_an_assignment_writes_nothing
    assert_empty paths("R=/s/resources; export D=/s/spec.md")
  end

  def test_a_word_with_a_variable_the_line_does_not_assign_is_left_out
    assert_empty paths("echo x > $NOPE/spec.md; rm ${NOPE}")
    assert_equal ["$HOME/spec.md", "${PLASTIC_HOME}/a.md"], paths("rm $HOME/spec.md ${PLASTIC_HOME}/a.md")
  end

  def test_a_folder_from_a_command_substitution_is_unknown
    assert_empty paths(%(R="$(cd .. && pwd)"; cd "$R" && rm spec.md))
    assert_equal ["/s/spec.md"], paths(%(R="$(cd .. && pwd)"; cd "$R" && rm /s/spec.md))
  end

  def test_a_command_inside_a_substitution_is_read
    assert_equal ["/s/spec.md"], paths("x=$(rm /s/spec.md)")
    assert_empty paths("x=$(cat /s/spec.md)")
  end

  def test_a_for_loop_writes_each_of_its_words
    assert_equal ["/s/a.md", "/s/b.md"], paths("for f in a b; do rm /s/$f.md; done")
    assert_empty paths("for f in a b; do cat /s/$f.md; done")
  end

  def test_a_script_on_a_pipe_is_read
    assert_equal ["/s/a.md"], paths(%(echo 'File.write("/s/a.md", 1)' | ruby))
    assert_empty paths(%(echo 'puts File.read("/s/a.md")' | ruby))
  end

  def test_a_script_given_to_a_shell_is_read_as_shell
    assert_equal ["/s/a.md"], paths("bash -c 'cd /s && echo x > a.md'")
    assert_empty paths("bash -c 'cd /s && cat a.md'")
  end

  def test_a_subshell_keeps_its_cd_to_itself
    assert_equal ["a.md"], paths("(cd /s && cat a.md); rm a.md")
    assert_equal ["/s/a.md"], paths("(cd /s && rm a.md); cat a.md")
  end
end

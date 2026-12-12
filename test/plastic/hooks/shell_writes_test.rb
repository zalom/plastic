# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_writes"

# The paths a shell command line writes. Each form has a line the guard must catch and one it must leave alone.
class ShellWritesTest < Minitest::Test
  def paths(line) = Plastic::Hooks::ShellWrites.paths(line)

  def unread(line) = Plastic::Hooks::ShellWrites.new.read(line).unread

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

  def test_a_script_given_to_a_shell_reads_the_words_after_it_as_its_arguments
    assert_equal ["/s/spec.md"], paths(%(sh -c 'rm "$1"' _ /s/spec.md))
    assert_equal ["/s/a.md", "/s/b.md"], paths(%(bash -c 'rm "$@"' _ /s/a.md /s/b.md))
    assert_empty paths(%(sh -c 'cat "$1"' _ /s/spec.md))
  end

  def test_the_text_printf_pipes_into_a_shell_is_read_as_shell
    assert_equal ["/s/spec.md"], paths(%(printf '%s\\n' 'rm /s/spec.md' | sh))
    assert_empty paths(%(printf '%s\\n' 'cat /s/spec.md' | sh))
  end

  def test_eval_reads_its_words_as_commands_of_the_shell_itself
    assert_equal ["/s/spec.md"], paths(%(eval "echo x > /s/spec.md"))
    assert_equal ["/s/spec.md"], paths("eval cd /s; rm spec.md")
    assert_empty paths(%(eval "cat /s/spec.md"))
  end

  def test_source_reads_its_standard_input_as_commands
    assert_equal ["/s/spec.md"], paths(%(. /dev/stdin <<< "rm /s/spec.md"))
    assert_empty paths(%(source /dev/stdin <<< "cat /s/spec.md"))
  end

  def test_a_command_substitution_in_an_unquoted_here_document_body_is_read
    assert_equal ["/s/a.md", "/s/b.md"], paths("cat <<EOF\n$(rm /s/a.md)\n`rm /s/b.md`\nEOF")
    assert_empty paths("cat <<'EOF'\n$(rm /s/a.md)\n`rm /s/b.md`\nEOF")
  end

  def test_a_command_substitution_in_a_parameter_or_an_arithmetic_expansion_is_read
    assert_equal ["/s/a.md", "/s/b.md"], paths("echo ${NOPE:-$(rm /s/a.md)} $(( $(rm /s/b.md; echo 1) + 1 ))")
    assert_empty paths("echo ${NOPE:-$(cat /s/a.md)} $(( $(cat /s/b.md) + 1 ))")
  end

  def test_a_writing_script_writes_the_variables_it_names
    assert_equal ["/s/spec.md"], paths(%(F=/s/spec.md ruby -e 'File.write(ENV["F"], 1)'))
    assert_equal ["/s/spec.md"], paths(%(export F=/s/spec.md; ruby -e 'File.write(ENV["F"], 1)'))
    assert_empty paths(%(F=/s/spec.md ruby -e 'puts File.read(ENV["F"])'))
  end

  def test_a_writing_script_after_a_cd_writes_its_relative_paths_in_that_folder
    assert_equal ["/s/spec.md"], paths("cd /s && ruby -e 'File.write(%q(spec.md), 1)'")
    assert_empty paths("cd /s && ruby -e 'puts File.read(%q(spec.md))'")
  end

  def test_a_link_writes_the_path_it_links_to_as_well
    assert_equal ["/s", "/tmp/l"], paths("ln -sfn /s /tmp/l; cat /tmp/l/spec.md")
    assert_empty paths("ls -l /s /tmp/l")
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
    assert_equal ["$()"], unread(%(eval "$(ssh-agent -s)"))
    assert_equal ["cd $() && ls"], unread(%(bash -c "cd $(git rev-parse --show-toplevel) && ls"))
    assert_equal ["$()\n"], unread("bash -s <<EOF\n$(cat a.sh)\nEOF")
    assert_equal ["$()"], unread(%(X="$(cat a.sh)"; sh -c "$X"))
    assert_equal ["$()"], unread(%(echo "$(cat a.sh)" | sh))
  end

  def test_a_substitution_outside_a_script_leaves_the_line_read
    [%(X="$(cat a.sh)"; echo "$X"), %(bash "$(pwd)/tool.sh"), %(bash -c 'echo $(date)'), "bash <<'EOF'\necho $(date)\nEOF"].each do |line|
      assert_empty unread(line), line
    end
  end
end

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

  def test_a_default_value_is_read_when_the_line_does_not_assign_its_variable
    assert_equal ["/s/spec.md"], paths("rm ${D:-/s/spec.md}")
    assert_equal ["/t"], paths("D=/t; rm ${D:-/s/spec.md}")
    assert_equal ["/s/spec.md"], paths(%(bash -c "${X:-$(echo rm /s/spec.md)}"))
  end

  def test_a_verb_the_words_do_not_show_writes_each_of_its_arguments
    assert_equal ["/s/a.md"], paths("$X /s/a.md")
    assert_equal ["/s/a.md"], paths(%(bash -c "$X /s/a.md"))
    assert_empty paths("$HOME/bin/tool /s/a.md")
  end

  def test_a_wrapper_runs_the_command_after_its_options
    ["timeout -s KILL 5 rm /s/a.md", "xargs -n 1 rm /s/a.md", "busybox rm /s/a.md", "nice -n 5 rm /s/a.md",
      "/usr/bin/sudo -u root rm /s/a.md", "env -i /bin/sh -c 'rm /s/a.md'"].each do |line|
      assert_equal ["/s/a.md"], paths(line), line
    end
  end

  def test_find_runs_each_exec_and_ssh_runs_its_command_in_a_shell
    assert_equal ["/s/a.md", "/s/b.md", "/s/c.md"], paths("find /s -exec rm /s/a.md \\; -execdir rm /s/b.md +; ssh -p 22 host 'rm /s/c.md'")
    assert_empty paths("find /s -exec cat {} \\; ; ssh host cat /s/a.md")
  end

  def test_each_shell_reads_its_script
    %w[sh bash zsh dash ksh mksh yash posh ash fish csh tcsh].each do |shell|
      assert_equal ["/s/a.md"], paths("#{shell} -c 'rm /s/a.md'"), shell
    end
  end
end

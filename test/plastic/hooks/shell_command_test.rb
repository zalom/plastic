# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/shell_command"
require_relative "../../../lib/plastic/hooks/shell_lexer"

# One simple command of a shell line: the paths it writes, the folder a cd moves to, the variables it assigns and the
# text it passes down a pipe.
class ShellCommandTest < Minitest::Test
  Redirect = Plastic::Hooks::ShellLexer::Redirect

  def command(line, redirects = [])
    Plastic::Hooks::ShellCommand.new(line.split, redirects.map { |op, target, body| Redirect.new(op:, target:, body:, inner: [], substituted: []) })
  end

  def written(line, redirects = []) = command(line, redirects).written

  def test_an_output_redirection_is_written_and_an_input_or_a_descriptor_is_not
    assert_equal %w[a b c d e f], written("echo", [[">", "a"], [">>", "b"], [">|", "c"], ["&>", "d"], ["<>", "e"], [">&", "f"]])
    assert_empty written("cat", [["<", "a"], [">&", "2"], [">&", "-"], ["<<", "EOF", "rm a\n"]])
  end

  def test_a_command_that_changes_files_writes_each_argument
    %w[rm rmdir mv touch mkdir truncate unlink ln tee vi vim nvim nano emacs ed ex].each do |verb|
      assert_equal %w[a b], written("#{verb} -f a b"), verb
    end
  end

  def test_a_read_writes_nothing
    %w[cat grep ls head wc sqlite3 git].each { |verb| assert_empty written("#{verb} -n a b"), verb }
  end

  def test_a_copy_writes_its_last_argument_and_a_mode_change_skips_its_mode
    assert_equal %w[b], written("cp -r a b")
    assert_equal %w[a], written("chmod 755 a")
  end

  def test_dd_writes_its_output_file
    assert_equal %w[b], written("dd if=a of=b")
  end

  def test_sed_writes_its_files_only_in_place_and_never_its_script
    assert_equal %w[a], written("sed -i s/x/y/ a")
    assert_equal %w[a], written("sed -i -e s/x/y/ a")
    assert_empty written("sed -n 1,5p a")
  end

  def test_perl_and_ruby_in_place_write_their_files_but_not_their_script
    assert_equal %w[a], written("perl -pi -e s/x/y/ a")
    assert_equal %w[a], written("ruby -i -pe sub(1,2) a")
  end

  def test_perl_and_ruby_not_in_place_write_nothing
    assert_empty written("ruby -rfileutils -e p a")
    assert_empty written("perl -ne print a")
  end

  def test_a_leading_wrapper_reserved_word_or_assignment_is_skipped
    ["sudo -n rm a", "if rm a", "do rm a", "FOO=1 rm a", "env -i FOO=1 rm a", "! rm a"].each do |line|
      assert_equal %w[a], written(line), line
    end
  end

  def test_an_assignment_on_its_own_or_after_export_sets_a_variable
    assert_equal({ "D" => ["/a"], "E" => ["b"] }, command("D=/a E=b").assignments)
    assert_equal({ "D" => ["/a"] }, command("export D=/a E").assignments)
    assert_empty command("FOO=1 rm a").assignments
  end

  def test_a_for_loop_sets_its_variable_to_each_word
    assert_equal({ "f" => %w[a b] }, command("for f in a b").assignments)
  end

  def test_a_cd_names_its_folder_or_home_and_nil_when_the_words_do_not_show_it
    assert_equal ["x", "~", nil, "x", nil, nil], ["cd x", "cd", "cd -", "cd -P x", "popd", "pushd"].map { |line| command(line).folder }
    assert_predicate command("cd x"), :cd?
    refute_predicate command("ls x"), :cd?
  end

  def test_the_output_is_a_here_document_body_or_the_arguments
    assert_equal "puts 1\n", command("cat", [["<<", "EOF", "puts 1\n"]]).output
    assert_equal "a b", command("echo -n a b").output
  end

  def test_the_output_of_printf_fills_its_format_once_for_each_round_of_values
    printf = Plastic::Hooks::ShellCommand.new(["printf", "%s %s\\n", "rm", "a", "rm", "b"])

    assert_equal "rm a\nrm b\n", printf.output
    assert_equal "x", command("printf x").output
  end

  def test_the_environment_is_the_assignments_before_the_command
    assert_equal({ "F" => ["/a"], "G" => ["b"] }, command("F=/a env G=b ruby -e x").environment)
    assert_empty command("ruby -e F=/a").environment
  end
end

# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/guard_verdict"

# How the guard reads a shell command: the folder each cd moves to, the variables and globs of a write, and the scripts
# of the interpreters. A read passes, and a program file is not read. Each write form has a sample the guard must catch
# and one it must leave alone. GuardVerdictSubstitutionTest holds the forms of a substitution and of standard input.
class GuardVerdictShellTest < Plastic::TestCase
  include LifecycleHelper

  WRITE_FORMS = ["vim FILE", "nano FILE", "ruby -i -pe 'sub(1, 2)' FILE", "perl -pi -e 's/a/b/' FILE", "echo x &> FILE",
    "sh -c 'rm FILE'", "printf 'rm FILE' | sh", "python3 - <<'PY'\nopen(\"FILE\", \"w\")\nPY",
    "awk '{print > \"FILE\"}' /dev/null", "sh -c 'rm \"$1\"' _ FILE", "printf '%s\\n' 'rm FILE' | sh", "eval \"echo x > FILE\"",
    "cat <<EOF\n$(rm FILE)\nEOF", "echo ${NOPE:-$(rm FILE)}", "echo $(( $(rm FILE; echo 1) + 1 ))",
    "F=FILE ruby -e 'File.write(ENV[\"F\"], 1)'", "ln -sfn FILE /tmp/guard-link"].freeze

  def setup
    super
    @intent = open_intent
    @project = Dir.mktmpdir("guard-project")
  end

  def teardown
    FileUtils.rm_rf(@project)
    super
  end

  def verdict = Plastic::Hooks::GuardVerdict.new(home: @plastic_home, cwd: @project)

  def path(name) = store_path("#{@intent.dir}/#{name}")

  def shell(command) = verdict.reason("Bash", { command: })

  def test_a_relative_write_after_a_cd_into_the_intent_folder_is_refused
    folder = path("")

    ["cd #{folder} && echo x > spec.md", "cd '#{folder}'; rm -f spec.md", "cd #{File.dirname(folder)} && touch #{File.basename(folder)}/spec.md",
      "cd /tmp && cd #{folder} && sed -i '' 's/a/b/' outcome.md", "(cd #{folder} && echo x >| spec.md)",
      "cd #{folder} && ruby -e 'File.write(\"spec.md\", 1)'", "cd #{folder} && ruby -e 'File.write(%q(spec.md), 1)'"].each do |command|
      refute_nil shell(command), command
    end
  end

  def test_a_cd_that_leaves_the_intent_folder_is_followed
    folder = path("")

    ["cd #{folder} && echo x > resources/tmp/a.md", "cd #{folder} && cd /tmp && echo x > spec.md",
      "(cd #{folder} && cat spec.md); echo x > spec.md", "cd #{folder} && cat spec.md > /tmp/spec.md"].each do |command|
      assert_nil shell(command), command
    end
  end

  def test_a_cd_with_no_folder_goes_home
    home = File.dirname(@plastic_home)
    relative = path("spec.md").delete_prefix("#{home}/")
    guard = Plastic::Hooks::GuardVerdict.new(home: @plastic_home, cwd: @project, user_home: home)

    refute_nil guard.reason("Bash", { command: "cd && rm #{relative}" })
    assert_nil guard.reason("Bash", { command: "cd - && rm #{relative}" })
  end

  def test_each_inline_script_form_that_names_a_core_file_is_refused
    spec = path("spec.md")

    ["ruby -ne 'File.write(\"#{spec}\", 1)' /dev/null", "python3 -Ic 'open(\"#{spec}\", \"w\")'", "node --eval 'fs.writeFileSync(\"#{spec}\", 1)'",
      "bash -lc 'echo x > #{spec}'", "/usr/bin/python3.12 -c 'open(\"#{spec}\", \"w\")'", "echo 'File.write(\"#{spec}\", 1)' | ruby",
      "perl -e 'open(F, \">#{spec}\")'"].each do |command|
      refute_nil shell(command), command
    end
  end

  def test_a_program_file_is_not_read
    assert_nil shell("ruby tool.rb #{path("spec.md")}")
  end

  def test_a_read_of_an_intent_folder_passes
    folder = path("")

    ["cd #{store_path("store")} && ls", "cd #{folder} && ls && cat spec.md", "cd #{folder} && grep -n Goal spec.md | head -3",
      "cd #{folder} && sed -n 1,5p spec.md", "sqlite3 -readonly #{store_path("work_graph.db")} 'select 1'",
      "cd #{folder} && ruby -e 'puts File.read(\"spec.md\")'", "cd #{folder} && ruby -e 'puts File.read(%q(spec.md))'",
      "python3 -c 'print(open(\"#{folder}spec.md\").read())'",
      "node -e 'console.log(require(\"fs\").readFileSync(\"#{folder}spec.md\", \"utf8\"))'",
      "cat <<'EOF' > #{folder}resources/tmp/n.md\necho x > #{folder}spec.md\nEOF"].each do |command|
      assert_nil shell(command), command
    end
  end

  def test_each_further_write_form_is_refused_on_a_core_file_and_passes_under_resources
    WRITE_FORMS.each do |form|
      refute_nil shell(form.gsub("FILE", path("spec.md"))), form
      assert_nil shell(form.gsub("FILE", path("resources/tmp/a.md"))), form
    end
  end

  def test_an_assigned_variable_is_read_in_a_write_position
    refute_nil shell("D=#{path("")}; echo x > $D/spec.md")
    assert_nil shell("D=#{path("resources/tmp")}; echo x > $D/a.md")
  end

  def test_a_glob_in_a_write_position_is_read_against_the_files_on_disk
    FileUtils.mkdir_p(path("resources/tmp"))
    File.write(path("resources/tmp/a.md"), "x")

    assert_nil shell("rm #{path("resources/tmp")}/*.md")
    refute_nil shell("rm #{path("")}*.md")
  end

  def test_the_resources_folder_itself_is_open
    assert_nil verdict.reason("Write", { file_path: path("resources") })
    assert_nil shell("mkdir -p #{path("resources")}")
    refute_nil shell("mkdir -p #{path("notes")}")
  end
end

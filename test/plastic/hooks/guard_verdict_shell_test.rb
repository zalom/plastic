# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/guard_verdict"

# How the guard reads a shell command: the folder each cd moves to, the variables and globs of a write, and the scripts
# of the interpreters. A read passes, and a program file is not read. Each write form has a sample the guard must catch
# and one it must leave alone.
class GuardVerdictShellTest < Plastic::TestCase
  include LifecycleHelper

  WRITE_FORMS = ["vim FILE", "nano FILE", "ruby -i -pe 'sub(1, 2)' FILE", "perl -pi -e 's/a/b/' FILE", "echo x &> FILE",
    "sh -c 'rm FILE'", "printf 'rm FILE' | sh", "python3 - <<'PY'\nopen(\"FILE\", \"w\")\nPY",
    "awk '{print > \"FILE\"}' /dev/null", "sh -c 'rm \"$1\"' _ FILE", "printf '%s\\n' 'rm FILE' | sh", "eval \"echo x > FILE\"",
    "cat <<EOF\n$(rm FILE)\nEOF", "echo ${NOPE:-$(rm FILE)}", "echo $(( $(rm FILE; echo 1) + 1 ))",
    "F=FILE ruby -e 'File.write(ENV[\"F\"], 1)'", "ln -sfn FILE /tmp/guard-link"].freeze

  # The forms of the second review and their neighbors: a quote in a here-document inside a substitution, a shell that
  # reads its script on standard input with -s, a -- or another flag after -c, and a script or a word that a
  # substitution prints. Each is split from the next by a line of three dashes.
  PRINTED_FORMS = <<~'FORMS'.split("\n---\n").map(&:chomp).freeze
    echo "$(cat <<'EOF'
    it's
    EOF
    )" > FILE
    ---
    git commit -m "$(cat <<'EOF'
    fix: don't break
    EOF
    )" && rm FILE
    ---
    X="$(cat <<'EOF'
    say "hi
    EOF
    )"; rm FILE
    ---
    X="$(cat <<'EOF'
    it's here
    EOF
    )"; echo "$X" > FILE
    ---
    echo "${X:-$(cat <<'EOF'
    it's
    EOF
    )}" > FILE
    ---
    echo $(cat <<'EOF'
    it's (a
    EOF
    ) > FILE
    ---
    diff <(cat <<'EOF'
    it's
    EOF
    ) /dev/null; rm FILE
    ---
    x=$(cat <<EOF
    a)b
    EOF); rm FILE
    ---
    echo "$(echo a # it's
    )" > FILE
    ---
    bash -s -- FILE <<'EOF'
    rm "$1"
    EOF
    ---
    bash -s FILE <<'EOF'
    rm "$1"
    EOF
    ---
    bash -s x <<'EOF'
    rm FILE
    EOF
    ---
    sh -s x <<< 'rm FILE'
    ---
    zsh -s -- a FILE <<< 'rm "$2"'
    ---
    printf 'rm "$1"' | dash -xs FILE
    ---
    ksh -es -- FILE <<< 'rm "$@"'
    ---
    bash -c -- 'rm FILE'
    ---
    sh -c -- 'rm "$1"' _ FILE
    ---
    bash -c -x 'rm FILE'
    ---
    bash -cx 'rm FILE'
    ---
    sudo bash -o pipefail -c -- 'rm "$0"' FILE
    ---
    zsh -c -- 'rm FILE'
    ---
    bash -c "$(cat <<'EOF'
    rm FILE
    EOF
    )"
    ---
    ruby -e "$(cat <<'EOF'
    File.write("FILE", "x")
    EOF
    )"
    ---
    python3 -c "$(cat <<EOF
    import os; os.remove("FILE")
    EOF
    )"
    ---
    node -e "$(cat <<'EOF'
    require("fs").unlinkSync("FILE")
    EOF
    )"
    ---
    perl -e "$(cat <<'EOF'
    unlink "FILE";
    EOF
    )"
    ---
    eval "$(cat <<'EOF'
    rm FILE
    EOF
    )"
    ---
    sh -c "$(printf 'rm %s' FILE)"
    ---
    bash -c "$(echo rm FILE)"
    ---
    sh -c "`cat <<'EOF'
    rm FILE
    EOF
    `"
    ---
    S1="$(cat <<'EOF'
    rm FILE
    EOF
    )"; bash -c "$S1"
    ---
    bash <<< "$(echo "$(echo rm) FILE")"
    ---
    $(echo rm) FILE
    ---
    D=FILE; zsh -c "$(echo rm "$D")"
    ---
    source /dev/stdin <<< "$(cat <<'EOF'
    rm FILE
    EOF
    )"
    ---
    bash -s <<EOF
    $(echo rm FILE)
    EOF
  FORMS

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

  def test_each_form_a_substitution_or_standard_input_gives_is_refused_on_a_core_file_and_passes_under_resources
    PRINTED_FORMS.each do |form|
      refute_nil shell(form.gsub("FILE", path("spec.md"))), form
      assert_nil shell(form.gsub("FILE", path("resources/tmp/a.md"))), form
    end
  end

  def test_a_script_that_a_substitution_prints_unseen_is_refused_whatever_it_names
    [%(eval "$(ssh-agent -s)"), %(bash -c "$(cat /tmp/x.sh)"), %(ruby -e "$(curl -s https://example.org/x.rb)"),
      %(X="$(sed 1d /tmp/x)"; sh -c "$X"), %(bash -s a <<< "$(cat /tmp/x.sh)")].each do |command|
      assert_match(/command substitution/, shell(command), command)
    end
  end

  def test_a_substitution_that_gives_no_script_passes
    [%(X="$(cat /tmp/x)"; echo "$X"), %(bash "$(pwd)/tool.sh"), %(bash -c 'echo $(date)'),
      %(git commit -m "$(git log -1 --format=%s)")].each do |command|
      assert_nil shell(command), command
    end
  end
end

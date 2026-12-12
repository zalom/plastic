# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "support/child_process"
require_relative "../bin/lib/changelog_check"

# A throwaway git repository on the branch "work", cut from "main" after one commit that holds a
# package.json, a changelog and one shipped file.
module ChangelogCheckRepository
  CHANGELOG = "# Changelog\n\n## Unreleased\n\n- An earlier change.\n\n## 3.0.1\n\n- A released change.\n"

  def make_repository
    @repo = Dir.mktmpdir("changelog-check")
    git("init", "-q", "-b", "main")
    write("package.json", JSON.generate("version" => "3.0.1", "files" => %w[lib/ PLASTIC.md]))
    write("CHANGELOG.md", CHANGELOG)
    write("lib/a.rb", "A = 1\n")
    commit("the base")
    git("checkout", "-q", "-b", "work")
  end

  def git(*args)
    output, status = runner.call("-c", "user.name=Test", "-c", "user.email=test@example.invalid", *args)
    raise "git #{args.join(" ")} failed: #{output}" unless status.success?

    output
  end

  def runner = ->(*args) { ChildProcess.capture2e("git", "-C", @repo, *args) }

  def write(path, text)
    FileUtils.mkdir_p(File.dirname(File.join(@repo, path)))
    File.write(File.join(@repo, path), text)
  end

  def commit(message)
    git("add", "-A")
    git("commit", "-q", "-m", message)
  end

  def add_line = write("CHANGELOG.md", CHANGELOG.sub("## Unreleased\n\n", "## Unreleased\n\n- A new change.\n"))
end

# The command line of the changelog check, over a throwaway git repository: it reads the change
# since the merge base of BASE and HEAD, and fails a change to a shipped file that adds no line
# under "## Unreleased" in CHANGELOG.md.
class ChangelogCheckTest < Minitest::Test
  include ChangelogCheckRepository

  SCRIPT = File.expand_path("../bin/changelog-check", __dir__)
  FAILED = <<~TEXT
    Changelog check failed: this change touches 2 files the release ships and adds no line under ## Unreleased in CHANGELOG.md:
      PLASTIC.md
      lib/a.rb
    Add one line under ## Unreleased that says what changes for a user, in the style of the lines already there.
  TEXT

  def setup
    make_repository
    @out = StringIO.new
    @err = StringIO.new
  end

  def teardown = FileUtils.rm_rf(@repo)

  def check(*argv) = ChangelogCheck.new(root: @repo, out: @out, err: @err, git: runner).call(argv)

  def test_a_change_to_no_shipped_file_passes_and_says_so
    write("test/a_test.rb", "# a test\n")
    commit("a test")

    assert_equal 0, check("main")
    assert_equal "Changelog check passed: no file the release ships changed.\n", @out.string
    assert_empty @err.string
  end

  def test_a_shipped_change_with_a_new_line_under_unreleased_passes
    write("lib/a.rb", "A = 2\n")
    add_line
    commit("a change with its line")

    assert_equal 0, check("main")
    assert_equal "Changelog check passed: CHANGELOG.md has 1 new line under ## Unreleased.\n", @out.string
    assert_empty @err.string
  end

  def test_a_shipped_change_with_no_line_fails_and_names_each_shipped_file
    write("lib/a.rb", "A = 2\n")
    write("PLASTIC.md", "# Plastic\n")
    write("test/a_test.rb", "# a test\n")
    commit("a change with no line")

    assert_equal 1, check("main")
    assert_empty @out.string
    assert_equal FAILED, @err.string
  end

  def test_a_shipped_file_moved_out_of_a_shipped_folder_still_counts
    FileUtils.mkdir_p(File.join(@repo, "tools"))
    git("mv", "lib/a.rb", "tools/a.rb")
    commit("a move")

    assert_equal 1, check("main")
    assert_includes @err.string, "touches 1 file the release ships"
    assert_includes @err.string, "  lib/a.rb\n"
  end

  def test_the_change_is_read_from_the_merge_base_so_a_line_added_on_the_base_later_does_not_count
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")
    git("checkout", "-q", "main")
    add_line
    commit("a line on the base")
    git("checkout", "-q", "work")

    assert_equal 1, check("main")
  end

  def test_a_line_written_but_not_committed_counts
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")
    add_line

    assert_equal 0, check("main")
  end

  def test_an_unknown_base_is_a_git_error
    assert_equal 2, check("nowhere")
    assert_empty @out.string
    assert_includes @err.string, "Changelog check: cannot find the merge base of nowhere and HEAD"
  end

  def test_a_call_without_a_base_is_a_usage_error
    assert_equal 2, check
    assert_equal "usage: changelog-check BASE\n", @err.string
  end

  def test_a_package_json_with_no_files_list_is_an_error
    write("package.json", "{}")

    assert_equal 2, check("main")
    assert_includes @err.string, "Changelog check: cannot read the files list of package.json"
  end

  def test_the_script_exits_with_the_code_of_the_check
    write("lib/a.rb", "A = 2\n")
    commit("a change with no line")

    _out, err, status = ChildProcess.capture3("ruby", SCRIPT, "main", chdir: @repo)

    assert_equal 1, status.exitstatus
    assert_includes err, "Changelog check failed"
  end
end

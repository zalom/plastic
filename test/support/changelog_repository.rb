# frozen_string_literal: true

require "fileutils"
require "json"
require "tmpdir"
require_relative "child_process"

# A throwaway git repository for the changelog check, on the branch "work", cut from "main" after
# one commit that holds a package.json, a changelog and one shipped file. The includer removes
# @repo in its teardown.
module ChangelogRepository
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

  # Runs git in the repository through ChildProcess, as the check's own runner does with Open3.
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

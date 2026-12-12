# frozen_string_literal: true

require "json"
require "open3"
require_relative "changelog_guard"

# Docs: docs/contributing/TECHNICAL.md.
#
# Reads what the changelog check compares: the paths changed since the merge base of a branch and
# HEAD, with what is not committed yet, the files list of package.json, and the changelog at the
# merge base and in the checkout. ChangelogGuard decides.
class ChangelogChange
  CHANGELOG = "CHANGELOG.md"

  # Raised when the check cannot read what it compares.
  class Unreadable < StandardError; end

  def initialize(root, git: ->(*args) { Open3.capture2e("git", "-C", root, *args) })
    @root = root
    @git = git
  end

  def check(ref)
    base = merge_base(ref)
    ChangelogGuard.check(changed: changed(base), files:, base: git("show", "#{base}:#{CHANGELOG}").to_s, head: read(CHANGELOG))
  end

  private

  def merge_base(ref)
    git("merge-base", ref, "HEAD")&.strip or raise Unreadable, "cannot find the merge base of #{ref} and HEAD"
  end

  # Both sides of a move, so a file moved out of a shipped folder still counts.
  def changed(base) = git("diff", "--name-only", "--no-renames", base).to_s.split("\n")

  def files
    JSON.parse(read("package.json")).fetch("files")
  rescue JSON::ParserError, KeyError
    raise Unreadable, "cannot read the files list of package.json"
  end

  def read(name)
    path = File.join(@root, name)
    File.exist?(path) ? File.read(path) : ""
  end

  def git(*args)
    output, status = @git.call(*args)
    output if status.success?
  end
end

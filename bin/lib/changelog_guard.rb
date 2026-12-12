# frozen_string_literal: true

# Docs: docs/contributing/TECHNICAL.md.
#
# Decides whether a change owes a line under "## Unreleased" in CHANGELOG.md. A change to a file
# the release ships owes one: install.sh, or a file that the files list of package.json names.
# The caller reads git and the files; this module only compares, so a test needs no repository.
module ChangelogGuard
  HEADING = "## Unreleased"
  INSTALLER = "install.sh"

  # shipped: the changed files the release ships. added: the lines of the Unreleased section
  # that the merge base did not hold.
  Result = Data.define(:shipped, :added) do
    def ok? = shipped.empty? || added.any?
  end

  # changed: the paths changed since the merge base. files: the files list of package.json.
  # base and head: the text of CHANGELOG.md at the merge base and in the checkout.
  def self.check(changed:, files:, base:, head:)
    Result.new(shipped: changed.select { |path| shipped?(path, files) }.sort, added: unreleased(head) - unreleased(base))
  end

  # An entry that ends in a slash names a folder and every file below it.
  def self.shipped?(path, files)
    path == INSTALLER || files.any? { |entry| entry.end_with?("/") ? path.start_with?(entry) : path == entry }
  end

  # The lines of the Unreleased section that are not blank, up to the next heading of its level.
  def self.unreleased(text)
    lines = text.lines.map(&:strip)
    start = lines.index(HEADING) or return []
    lines.drop(start + 1).take_while { |line| !line.start_with?("## ") }.reject(&:empty?)
  end
  private_class_method :shipped?, :unreleased
end

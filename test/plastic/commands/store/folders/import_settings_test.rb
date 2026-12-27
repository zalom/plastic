# frozen_string_literal: true

require_relative "../../../../test_helper"

# The import writes no setting: what sync reads is the same after it.
class FoldersImportSettingsTest < Plastic::TestCase
  include ConfigHomes

  def run_command(*argv) = plastic(*argv, table: Plastic::CLI::TABLE)

  def settings = %w[sync.types sync.references].map { |key| run_command("config", "get", key).out }

  def scratch_documents = store_database.rows("SELECT path FROM documents").map { |row| row["path"] }.grep(%r{resources/tmp/})

  def test_the_sync_settings_and_the_scratch_rule_are_the_same_after_an_import
    seed_config(@plastic_home, "sync:\n  types: [html]\n  references: true\n")
    open = open_intent("Open", status: "in_progress")
    closed = open_intent("Done", status: "done")
    write("#{closed.dir}/resources/tmp/scratch.md", "# Scratch\n")
    before = settings
    run_command("store", "folders", "import")
    write("#{open.dir}/resources/tmp/scratch.md", "# Scratch\n")
    run_command("store", "sync", "up")

    assert_equal [before, [], true], [settings, scratch_documents, before.join.include?("html")]
  end
end

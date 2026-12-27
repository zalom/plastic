# frozen_string_literal: true

require_relative "../../../test_helper"

# With store.keeps set to database_only, a close takes the folder of the intent into the rows and removes it.
class IntentEndFoldersTest < Plastic::TestCase
  include LifecycleHelper

  def keep_in_database_only = cli("config", "set", "store.keeps", "database_only")

  def closed_in(setting)
    accepted_intent
    review_off
    write("store/1--alpha/resources/tmp/scratch.txt", "scratch\n")
    keep_in_database_only if setting == :database_only
    cli("intent", "end", "1")
  end

  def sqlar_names = store_database.rows("SELECT name FROM sqlar").map { |row| row["name"] }

  def test_with_database_only_the_end_removes_the_folder_and_keeps_its_files_in_rows
    result = closed_in(:database_only)

    assert_equal [0, false, ["store/1--alpha/resources/tmp/scratch.txt"]], [result.code, folder.exist?("store/1--alpha"), sqlar_names]
  end

  def test_with_the_default_setting_the_end_keeps_the_folder
    result = closed_in(:database_and_disk)

    assert_equal [0, true, []], [result.code, folder.exist?("store/1--alpha/intent.md"), sqlar_names]
  end

  def test_with_database_only_an_intent_with_no_folder_on_disk_ends_and_says_nothing_of_a_folder
    accepted_intent
    review_off
    keep_in_database_only
    FileUtils.rm_rf(folder.path("store/1--alpha"))
    result = cli("intent", "end", "1")

    assert_equal [0, false], [result.code, result.out.include?("folders import")]
  end

  def test_with_database_only_a_file_that_differs_from_its_rows_keeps_the_folder_and_the_close_stands
    accepted_intent
    review_off
    keep_in_database_only
    write("store/1--alpha/spec.md", "# Spec\n\nChanged by hand.\n")
    result = cli("intent", "end", "1")

    assert_equal [0, "done", true, true], [result.code, retrieval.intent("1").status, result.out.include?("not imported: store/1--alpha/spec.md"), folder.exist?("store/1--alpha/spec.md")]
  end

  def test_with_database_only_the_abandon_removes_the_folder
    open_intent
    write("store/1--alpha/resources/tmp/scratch.txt", "scratch\n")
    write("store/1--alpha/outcome.md", "# Outcome\n\nDropped.\n\n## Verification\n- Abandoned: dropped because the need went away\n- Reverted: nothing delivered\n")
    cli("store", "sync", "up")
    keep_in_database_only
    result = cli("intent", "abandon", "1")

    assert_equal [0, false, ["store/1--alpha/resources/tmp/scratch.txt"]], [result.code, folder.exist?("store/1--alpha"), sqlar_names]
  end
end

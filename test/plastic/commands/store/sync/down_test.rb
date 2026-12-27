# frozen_string_literal: true

require_relative "../../../../test_helper"

class SyncDownTest < Plastic::TestCase
  def sync_down = plastic("store", "sync", "down", table: Plastic::CLI::TABLE)

  def archive(intent, *options)
    plastic("intent", "archive", intent.intent_id, *options, table: Plastic::CLI::TABLE)
  end

  def test_sync_down_offers_the_next_action_once_the_files_hold_the_rows
    open_intent

    assert_call sync_down, code: 0, out: "next: plastic next\nbecause: the files hold every row that changed\n"
  end

  def test_sync_down_after_an_archive_prints_nothing_back
    intent = open_intent("Target", status: "done")
    archive(intent)

    assert_call sync_down, code: 0,
      out: "next: plastic next\nbecause: the files hold every row that changed\n"
    refute folder.exist?(intent.dir)
  end

  def test_a_file_changed_on_both_sides_is_refused_and_kept
    intent = open_intent("Unsynced", status: "future")
    path = "#{intent.dir}/#{intent.file}"
    archive(intent)
    plastic("intent", "unarchive", intent.intent_id, table: Plastic::CLI::TABLE)
    write(path, "owner edit after restore")

    result = sync_down

    assert_call result, code: 3, err: ["plastic: refused, changed on both sides since the last print, nothing written. " \
                                       "--overwrite PATH prints that record's rows over the file, --overwrite prints every record, " \
                                       "--merge applies the one-sided changes and lists the rest. The records: #{path}", OWNER_LINE.chomp]
    assert_equal "owner edit after restore", folder.read(path)
  end

  def keep_in_database_only = plastic("config", "set", "store.keeps", "database_only", table: Plastic::CLI::TABLE)

  def test_with_database_only_sync_down_exits_0_writes_no_file_and_says_nothing_is_printed
    intent = open_intent
    path = "#{intent.dir}/#{intent.file}"
    folder.delete(path)

    assert_equal 0, keep_in_database_only.code

    result = sync_down

    assert_call result, code: 0, out: ["nothing is printed: the store keeps its work in the database only (store.keeps)", "because: the files hold every row that changed"]
    refute folder.exist?(path)
  end

  def test_with_the_default_setting_sync_down_prints_a_missing_file_back
    intent = open_intent
    path = "#{intent.dir}/#{intent.file}"
    folder.delete(path)

    assert_call sync_down, code: 0, out: ["files:  #{path}", "because: the files hold every row that changed"]
    assert folder.exist?(path)
  end
end

# frozen_string_literal: true

require_relative "../../test_helper"

# With sync.keep_resources_edits on, a file under resources/ that changed since its last print stops no printing
# command and is not printed over: the rows keep their copy until a sync up or a report reads the file.
class RoutinePrintingResourcesTest < Plastic::TestCase
  include LifecycleHelper
  include HandEditHelper

  REPORT = "resources/output/reports/page.html"
  OTHER = "resources/output/reports/other.html"
  EDITED = "<p>edited</p>\n"

  def keep_edits = seed_config(@plastic_home, "global:\n  sync:\n    keep_resources_edits: true\n")

  def edited_report
    dir = specified.dir
    write("#{dir}/#{REPORT}", "<p>page</p>\n")
    cli("intent", "report", "1", REPORT)
    write("#{dir}/#{REPORT}", EDITED)
    "#{dir}/#{REPORT}"
  end

  def row(path) = retrieval.fetch("1", path)&.body

  def on_disk(path) = File.read(store_path(path))

  def test_with_the_setting_on_an_edited_report_lets_the_printing_commands_pass_and_stays_as_written
    keep_edits
    path = edited_report
    results = [%w[intent approve 1], %w[intent auto 1], ["node", "add", "1", "Deliver", "--criterion", KEY], %w[node claim 1 n1 --agent tester], ["intent", "note", "1", "a line"]].map { |args| cli(*args) }

    assert_equal [[0] * 5, EDITED, "<p>page</p>\n"], [results.map(&:code), on_disk(path), row(REPORT)], results.map(&:err).join
  end

  def test_with_the_setting_on_another_report_records_beside_an_edited_one
    keep_edits
    path = edited_report
    write("#{retrieval.intent("1").dir}/#{OTHER}", "<p>other</p>\n")
    result = cli("intent", "report", "1", OTHER)

    assert_equal [0, EDITED, "<p>other</p>\n"], [result.code, on_disk(path), row(OTHER)], result.err
  end

  def test_with_the_setting_on_a_report_of_the_edited_report_records_its_new_bytes
    keep_edits
    path = edited_report
    result = cli("intent", "report", "1", REPORT)

    assert_equal [0, EDITED, EDITED], [result.code, on_disk(path), row(REPORT)], result.err
    assert_includes result.out, "reported again: #{REPORT}"
  end

  def test_with_the_setting_on_sync_up_reads_the_edited_report_after_a_command_passed
    keep_edits
    edited_report
    passed = cli("intent", "note", "1", "a line")
    synced = cli("store", "sync", "up")

    assert_equal [0, 0, EDITED], [passed.code, synced.code, row(REPORT)], synced.err
  end

  def keep_file(name, bytes)
    store_graphs.databases.fetch(:store).transaction do |batch|
      batch.put(:sqlar, { name:, mode: 0o100644, mtime: 0, sz: bytes.bytesize, data: SQLite3::Blob.new(bytes), intent_id: "1", sha256: Digest::SHA256.hexdigest(bytes), origin_id: origin })
    end
    store_graphs.work.print_intent("1")
  end

  def test_with_the_setting_on_an_edited_kept_file_lets_approve_pass_and_stays_as_written
    keep_edits
    name = "#{specified.dir}/resources/kept.txt"
    keep_file(name, "kept\n")
    write(name, "edited\n")
    result = cli("intent", "approve", "1")

    assert_equal [0, "edited\n"], [result.code, on_disk(name)], result.err
  end

  def test_with_the_setting_on_an_edited_spec_still_refuses_approve
    keep_edits
    path = "#{specified.dir}/spec.md"
    write(path, "#{keyed_spec}\nEdited.\n")

    assert_refused(cli("intent", "approve", "1"), path)
  end

  def test_with_the_setting_on_an_edited_work_log_still_refuses_a_note
    keep_edits
    path = "#{edited_report.delete_suffix("/#{REPORT}")}/work.log"
    write(path, "by hand\n")

    assert_refused(cli("intent", "note", "1", "a line"), path)
  end

  def test_with_the_setting_on_an_edited_index_still_refuses_a_note
    keep_edits
    edited_report
    write("store/index.json", "{}\n")

    assert_refused(cli("intent", "note", "1", "a line"), "store/index.json")
  end

  def test_with_the_setting_off_an_edited_report_refuses_a_note_and_stays_as_written
    path = edited_report
    result = cli("intent", "note", "1", "a line")

    assert_refused(result, path)
    assert_equal EDITED, on_disk(path)
  end
end

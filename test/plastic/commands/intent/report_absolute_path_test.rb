# frozen_string_literal: true

require_relative "../../../test_helper"

class IntentReportAbsolutePathTest < Plastic::TestCase
  REPORT = "resources/output/reports/page.html"
  OUTSIDE = "is an absolute path outside the intent folder; give the path inside the intent folder"

  def call(path, env: {}) = plastic("intent", "report", "1", path, env:, table: Plastic::CLI::TABLE)

  def reported = store_database.rows("SELECT path FROM work_log WHERE kind = 'reported'").map { |row| row.fetch("path") }

  def documents = store_database.rows("SELECT path FROM documents").map { |row| row.fetch("path") }

  def dir = retrieval.intent("1").dir

  def absolute(rel, root = store_root) = File.join(root, dir, rel)

  def recorded(result) = [result.code, reported, documents.include?(REPORT)]

  def refused(result) = [result.code, reported, (result.out + result.err).include?(OUTSIDE)]

  # A link to the Plastic home, and the store root as the home through the link names it.
  def linked_root
    link = File.join(@home, "linked-home")
    File.symlink(@plastic_home, link)
    File.join(link, "stores", "global")
  end

  def setup
    super
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n")
    write("#{intent.dir}/#{REPORT}", "<p>page</p>\n")
    sync_up
  end

  def test_an_absolute_path_inside_the_intent_folder_records_the_relative_path
    assert_equal [0, [REPORT], true], recorded(call(absolute(REPORT)))
  end

  def test_the_result_line_and_the_outcome_name_the_relative_path
    result = call(absolute(REPORT))

    assert_includes result.out, "reported: #{REPORT}\n"
    assert_includes folder.read("#{dir}/outcome.md"), "- #{REPORT}\n"
  end

  def test_the_real_path_is_accepted_when_the_home_is_named_through_a_link
    root = linked_root

    assert_equal [0, [REPORT], true], recorded(call(absolute(REPORT), env: { "PLASTIC_HOME" => File.dirname(root, 2) }))
  end

  def test_the_path_through_the_link_is_accepted_when_the_home_is_named_through_it
    root = linked_root

    assert_equal [0, [REPORT], true], recorded(call(absolute(REPORT, root), env: { "PLASTIC_HOME" => File.dirname(root, 2) }))
  end

  def test_a_file_at_the_store_root_exits_1_and_says_it_is_outside
    write("secret.html", "<p>secret</p>\n")

    assert_equal [1, [], true], refused(call(File.join(store_root, "secret.html")))
  end

  def test_a_report_in_another_intent_folder_exits_1_and_says_it_is_outside
    other = open_intent("Beta")
    write("#{other.dir}/#{REPORT}", "<p>other</p>\n")

    assert_equal [1, [], true], refused(call(File.join(store_root, other.dir, REPORT)))
  end

  def test_a_name_that_only_starts_with_the_folder_name_is_outside
    write("#{dir}-copy.html", "<p>copy</p>\n")

    assert_equal [1, [], true], refused(call(File.join(store_root, "#{dir}-copy.html")))
  end

  def test_a_dot_dot_after_the_folder_exits_1_with_the_relative_path_named
    result = call(absolute("resources/output/reports/../../../outcome.md"))

    assert_equal [1, []], [result.code, reported]
    assert_includes result.out + result.err, "resources/output/reports/../../../outcome.md holds a . or .. part"
  end

  def test_a_place_outside_the_reports_folder_after_the_folder_exits_1
    write("#{dir}/resources/tmp/page.html", "<p>page</p>\n")
    result = call(absolute("resources/tmp/page.html"))

    assert_equal [1, []], [result.code, reported]
    assert_includes result.out + result.err, "resources/tmp/page.html is not in resources/output/reports"
  end
end

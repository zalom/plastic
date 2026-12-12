# frozen_string_literal: true

require_relative "../../../test_helper"

class IntentReportAbsolutePathTest < Plastic::TestCase
  REPORT = "resources/output/reports/page.html"
  OUTSIDE = "is an absolute path outside the intent folder; give the path inside the intent folder"

  def call(path) = plastic("intent", "report", "1", path, table: Plastic::CLI::TABLE)

  def reported = store_database.rows("SELECT path FROM work_log WHERE kind = 'reported'").map { |row| row.fetch("path") }

  def documents = store_database.rows("SELECT path FROM documents").map { |row| row.fetch("path") }

  def dir = retrieval.intent("1").dir

  def absolute(rel) = File.join(store_root, dir, rel)

  def recorded(result) = [result.code, reported, documents.include?(REPORT)]

  def refused(result) = [result.code, reported, (result.out + result.err).include?(OUTSIDE)]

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

  def test_unreport_takes_an_absolute_path_inside_the_intent_folder_too
    call(REPORT)
    result = plastic("intent", "unreport", "1", absolute(REPORT), "--reason", "recorded by mistake", table: Plastic::CLI::TABLE)

    assert_equal [0, false], [result.code, documents.include?(REPORT)]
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

  def test_a_double_slash_after_the_folder_exits_1_and_names_the_path_as_given
    given = "#{File.join(store_root, dir)}//#{REPORT}"
    result = call(given)

    assert_equal [1, []], [result.code, reported]
    assert_includes result.out + result.err, "#{given} holds a . or .. part or an empty part"
  end

  def test_an_absolute_path_with_a_dot_dot_part_is_refused_for_its_part_not_as_outside
    given = File.join(store_root, "elsewhere/..", dir, REPORT)
    result = call(given)

    assert_equal [1, []], [result.code, reported]
    assert_includes result.out + result.err, "#{given} holds a . or .. part or an empty part"
  end

  def test_a_place_outside_the_reports_folder_after_the_folder_exits_1
    write("#{dir}/resources/tmp/page.html", "<p>page</p>\n")
    result = call(absolute("resources/tmp/page.html"))

    assert_equal [1, []], [result.code, reported]
    assert_includes result.out + result.err, "resources/tmp/page.html is not in resources/output/reports"
  end
end

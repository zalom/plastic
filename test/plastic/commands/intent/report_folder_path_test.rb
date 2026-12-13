# frozen_string_literal: true

require_relative "../../../test_helper"

# plastic intent report and unreport with the intent folder itself as the path: report says the path is the folder, and
# both commands name the path as given, a closing slash too.
class IntentReportFolderPathTest < Plastic::TestCase
  REPORT = "resources/output/reports/page.html"
  ITSELF = "is the intent folder itself; give the path inside the intent folder"

  def call(*args) = plastic("intent", *args, table: Plastic::CLI::TABLE)

  def report(path) = call("report", "1", path)

  def unreport(path) = call("unreport", "1", path, "--reason", "recorded by mistake")

  def lines = store_database.rows("SELECT kind, path FROM work_log WHERE kind IN ('reported', 'removed')").map(&:values)

  def dir = retrieval.intent("1").dir

  def intent_folder = File.join(store_root, dir)

  # The exit code, standard output, standard error and the report lines of the work log after the call.
  def answer(result) = [result.code, result.out, result.err, lines]

  def setup
    super
    intent = open_intent
    write("#{intent.dir}/outcome.md", "# Outcome\n")
    write("#{intent.dir}/#{REPORT}", "<p>page</p>\n")
    sync_up
  end

  def test_report_with_the_folder_exits_1_and_says_it_is_the_folder_itself
    assert_equal [1, "", "plastic: #{intent_folder} #{ITSELF}\n", []], answer(report(intent_folder))
  end

  def test_report_with_the_folder_and_a_closing_slash_names_the_path_as_given
    assert_equal [1, "", "plastic: #{intent_folder}/ #{ITSELF}\n", []], answer(report("#{intent_folder}/"))
  end

  def test_report_with_the_folder_with_its_links_resolved_says_it_is_the_folder_itself
    real = File.realpath(intent_folder)

    assert_equal [1, "", "plastic: #{real}/ #{ITSELF}\n", []], answer(report("#{real}/"))
  end

  def test_report_with_the_folder_writes_nothing_to_the_outcome
    report("#{intent_folder}/")

    assert_equal "# Outcome\n", folder.read("#{dir}/outcome.md")
  end

  def test_unreport_with_the_folder_and_a_closing_slash_names_the_path_as_given
    report(REPORT)
    expected = "plastic: #{intent_folder}/ is no recorded report of intent 1; nothing to remove\n"

    assert_equal [1, "", expected, [["reported", REPORT]]], answer(unreport("#{intent_folder}/"))
  end

  def test_unreport_with_the_folder_and_no_closing_slash_keeps_its_words
    expected = "plastic: #{intent_folder} is no recorded report of intent 1; nothing to remove\n"

    assert_equal [1, "", expected, []], answer(unreport(intent_folder))
  end
end

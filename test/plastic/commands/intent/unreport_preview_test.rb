# frozen_string_literal: true

require_relative "../../../test_helper"

# The dry run of plastic intent unreport, on homes of their own: the test's own home sits inside a transaction, which the
# disposable copy of a preview cannot read.
class IntentUnreportPreviewTest < Plastic::TestCase
  REPORT = "resources/output/reports/page.html"

  def seed_report(home)
    seed_intents(home, "Alpha")
    folder = Dir.glob(File.join(home, "stores", "global", "store", "1--*")).first
    FileUtils.mkdir_p(File.join(folder, File.dirname(REPORT)))
    File.write(File.join(folder, REPORT), "<p>page</p>\n")
    start_in(home)
    call_in(home, "intent", "report", "1", REPORT)
  end

  def folder_of(home) = Dir.glob(File.join(home, "stores", "global", "store", "1--*")).first

  # The unreport call of each home, with the report named by `spelling` from the intent folder of that home.
  def unreport_at(spelling) = ->(home) { ["intent", "unreport", "1", spelling.call(folder_of(home)), "--reason", "recorded by mistake"] }

  # The exit code and the error of the preview and of the call, each with its own home read as HOME.
  def answers(twin) = [[twin.previewed, twin.first], [twin.applied, twin.second]].map { |result, home| [result.code, result.err.gsub(home, "HOME")] }

  def test_the_dry_run_with_an_absolute_path_answers_as_the_call_does
    twin = twin_run_in(unreport_at(->(folder) { File.join(folder, REPORT) })) { |home| seed_report(home) }

    assert_equal 0, twin.applied.code, twin.applied.err
    assert_preview_matches_apply(twin)
  end

  def test_the_dry_run_with_the_absolute_path_its_links_resolved_answers_as_the_call_does
    twin = twin_run_in(unreport_at(->(folder) { File.join(File.realpath(folder), REPORT) })) { |home| seed_report(home) }

    assert_equal 0, twin.applied.code, twin.applied.err
    assert_preview_matches_apply(twin)
  end

  def test_the_dry_run_names_a_double_slash_path_as_given_in_the_words_of_the_call
    twin = twin_run_in(unreport_at(->(folder) { "#{File.realpath(folder)}//#{REPORT}" })) { |home| seed_report(home) }
    previewed, applied = answers(twin)

    assert_equal [1, applied, []], [applied.first, previewed, twin.changed_paths]
    assert_includes applied.last, "//#{REPORT} is no recorded report of intent 1"
  end

  def test_the_dry_run_names_the_intent_folder_with_a_closing_slash_as_given_in_the_words_of_the_call
    twin = twin_run_in(unreport_at(->(folder) { "#{folder}/" })) { |home| seed_report(home) }
    previewed, applied = answers(twin)

    assert_equal [1, applied, []], [applied.first, previewed, twin.changed_paths]
    assert_match %r{\Aplastic: HOME/stores/global/store/1--[^/]+/ is no recorded report of intent 1; nothing to remove\n}, applied.last
  end

  def test_the_dry_run_changes_nothing_and_answers_as_the_call_does
    twin = twin_run("intent", "unreport", "1", REPORT, "--reason", "recorded by mistake") { |home| seed_report(home) }

    assert_equal 0, twin.applied.code, twin.applied.err
    assert_preview_matches_apply(twin)
  end

  def test_the_dry_run_of_a_move_changes_nothing_and_answers_as_the_call_does
    twin = twin_run("intent", "unreport", "1", REPORT, "--reason", "recorded by mistake", "--to-tmp") { |home| seed_report(home) }

    assert_equal 0, twin.applied.code, twin.applied.err
    assert_preview_matches_apply(twin)
  end
end

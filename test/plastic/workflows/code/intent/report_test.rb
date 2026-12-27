# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/code/intent/report"

# The step that records a report hands the work writer the ReportFile the command found.
class WorkflowReportTest < Minitest::Test
  Intent = Struct.new(:intent_id, :dir)
  Work = Struct.new(:given) { def report_intent(*args) = (self.given = args) && "uri" }
  Context = Struct.new(:work, :report, :settings, :reference) do
    def []=(_key, value)
      self.reference = value
    end
  end
  Mandatory = Struct.new(:names) { def mandatory?(path) = names.include?(path) }
  Settings = Struct.new(:selection)
  Said = Struct.new(:report, :state, :restated)
  PATH = "resources/output/reports/a.html"
  Selection = Struct.new(:reports)

  def test_the_step_passes_the_report_file_and_the_setting_text
    work = Work.new
    report = Plastic::Graph::Knowledge::Intent::ReportFile.new(Intent.new("1", "store/1--x"), "resources/output/reports/a.html")
    context = Context.new(work, report, Settings.new(Selection.new(Mandatory.new(%w[resources/output/reports/a.html]))))

    Plastic::Workflows::Code::Intent::Report.write(context)

    assert_equal [[report, "mandatory"], "uri"], [work.given, context.reference]
  end

  def said(state, restated) = Plastic::Workflows::Code::Intent::Report.said(Said.new(Plastic::Graph::Knowledge::Intent::ReportFile.new(Intent.new("1", "store/1--x"), PATH), state, restated))

  def test_a_first_record_names_the_path_inside_the_intent_folder
    assert_equal "reported: #{PATH}", said(Plastic::Graph::Knowledge::Intent::Reporter::State.new(:new, "abc"), nil)
  end

  def test_a_rewritten_outcome_line_names_the_path_inside_the_intent_folder
    assert_equal Plastic::Workflows::Code::Intent::Report.restated_words(PATH), said(nil, true)
  end
end

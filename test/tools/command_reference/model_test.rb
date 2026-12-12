# frozen_string_literal: true

require_relative "../../command_reference_helper"

class CommandReferenceModelTest < Minitest::Test
  include CommandReferenceHelper

  STEP_LINE = /\b(gate|read|step|forget_stop)\b/

  def rows_of(page) = page.flows.flat_map { |flow| flow.rows }

  def test_every_table_row_yields_one_page
    assert_equal Plastic::CLI::TABLE.size, CommandReferenceHelper.pages.size
    assert_equal Plastic::CLI::TABLE.keys.sort, CommandReferenceHelper.pages.values.map(&:words).sort
  end

  def test_a_routine_lists_its_workflows_in_order
    assert_equal %i[code_prepare_ending agent_finish_intent agent_check_delivery code_close_intent agent_wind_down_intent], page("intent end").flows.map(&:key)
    assert_equal :routine, page("intent end").kind
  end

  def test_a_routine_with_its_own_call_keeps_the_code_before_the_workflows
    own = page("update").own_call

    assert_equal "lib/plastic/commands/update.rb", own.file
    assert_includes own.code.join("\n"), "raise Usage"
    assert_nil page("intent abandon").own_call
  end

  def test_a_command_from_an_included_module_shows_the_module_call
    own = page("store backup list").own_call

    assert_equal "lib/plastic/cli/one_store.rb", own.file
    assert_includes own.code.first, "def call"
  end

  def test_a_command_with_no_workflow_gets_one_box_for_its_call
    project = page("status")

    assert_equal :command, project.kind
    assert_empty project.flows
    assert_includes project.own_call.code.join("\n"), "output.rows"
  end

  def test_a_hook_gets_one_box_for_respond_and_is_found_under_hooks
    hook = page("hook end")

    assert_equal :hook, hook.kind
    assert_equal "lib/plastic/hooks/end.rb", hook.file
    assert_includes hook.own_call.code.first, "def respond"
  end

  def test_every_row_links_a_line_that_holds_its_own_statement
    CommandReferenceHelper.pages.each_value { |page| rows_of(page).each { |row| assert_row_statement(page, row) } }
  end

  def assert_row_statement(page, row)
    label = "#{page.words}: #{row.name} at #{row.file}:#{row.line}"

    refute_nil row.line, label
    text = source_line(row.file, row.line)

    assert_match STEP_LINE, text, label
    assert statement?(row, text), "#{label}: #{text.strip}"
  end

  def statement?(row, text)
    code = text.strip
    return code.start_with?("def forget_stop") if row.name == "forget a stop of an earlier call"

    literal = code[/\A\w+\s*\(?\s*"([^"]*)"/, 1]
    code.match?(/\A(?:def \w+ = )?(gate|read|step|agent)\b/) && (literal.nil? || literal.include?("\#{") || literal == row.name)
  end

  def test_every_outcome_links_its_outcome_line_or_the_workflow
    CommandReferenceHelper.pages.each_value do |page|
      page.flows.flat_map(&:outcomes).each do |outcome|
        assert_match(/\boutcome\b/, source_line(outcome.file, outcome.line), "#{page.words}: #{outcome.name}")
      end
    end
  end

  def test_shared_and_class_method_steps_link_the_file_that_holds_them
    assert_equal ["lib/plastic/workflows/code/sync/up/preview.rb", "lib/plastic/workflows/sync_steps.rb"], gate_rows("store sync up").map(&:file).uniq.sort
  end

  def test_every_row_of_node_claim_and_store_sync_up_has_a_file_and_a_line_that_match
    ["node claim", "store sync up"].each do |words|
      rows_of(page(words)).each do |row|
        refute_nil row.file, "#{words}: #{row.name}"
        assert_match STEP_LINE, source_line(row.file, row.line), "#{words}: #{row.name}"
      end
    end
  end

  def gate_rows(words) = page(words).flows.flat_map(&:rows).select { |row| row.kind == :gate }

  def test_the_intent_start_page_builds_and_links_a_method_check_to_its_definition
    row = page("intent start").flows.flat_map(&:rows).find { |found| found.check.to_s.include?("in_progress") }

    refute_nil row
    assert_includes source_line(row.file, row.line), "delivery_started?"
  end

  def test_a_forgotten_stop_links_the_workflow_base_file
    row = CommandReferenceHelper.pages.values.flat_map { |page| rows_of(page) }.find { |found| found.name == "forget a stop of an earlier call" }

    assert_equal "lib/plastic/code_workflow.rb", row.file
    assert_match(/def forget_stop/, source_line(row.file, row.line))
  end

  def test_every_row_line_exists_in_the_rows_own_file
    CommandReferenceHelper.pages.each_value do |page|
      rows_of(page).each do |row|
        total = File.readlines(File.join(CommandReferenceHelper::ROOT, row.file)).size

        assert_operator row.line, :<=, total, "#{page.words}: #{row.name}"
      end
    end
  end

  def test_the_model_takes_a_class_as_well_as_a_table_key
    model = CommandReference::Model.new(CommandReferenceHelper::ROOT)

    assert_equal model.page("version").words, model.page(Plastic::Commands::Version).words
  end
end

# frozen_string_literal: true

require "minitest/autorun"
require "yaml"

# Done criteria c5 and c6 of intent 546: PLASTIC.md states the report placement rule, the layout file's purpose lines
# match it, and the conventions the page states hold in the code and the usage page.
class PlasticMdConventionsTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  PAGE = File.read(File.join(ROOT, "PLASTIC.md")).gsub(/\s+/, " ")
  FOLDERS = YAML.safe_load_file(File.join(ROOT, "lib/plastic/layout.yml")).dig("resources", "folders")
  USAGE = File.read(File.join(ROOT, "docs/usage/commands.md")).gsub(/\s+/, " ")

  def purpose(role) = FOLDERS.fetch(role).fetch("purpose")

  def test_the_page_sends_any_other_report_or_check_to_tmp
    assert_includes PAGE, "Any other report or check goes to `resources/tmp`."
  end

  def test_the_reports_folder_holds_only_a_report_asked_for_or_the_result
    assert_includes purpose("reports"), "A report that was asked for or is the result of the work"
    assert_includes purpose("reports"), "Any other report or check goes to resources/tmp/."
  end

  def test_the_tmp_folder_takes_any_other_report_or_check
    assert_includes purpose("tmp"), "any other report or check"
  end

  def test_the_page_and_the_usage_page_name_only_the_hook_as_a_command_without_json
    assert_includes PAGE, "`--json` gives any command's result as data, except `plastic hook`."
    assert_includes USAGE, "`plastic hook EVENT` does not take `--json`."
    refute_includes USAGE, "The installer commands and"
  end
end

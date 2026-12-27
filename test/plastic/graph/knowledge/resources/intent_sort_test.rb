# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/resources/sort_plan"
require_relative "../../../../test_helpers/resources_homes"

# The sort of one intent folder reads the links of its Markdown and HTML files as text. A file whose bytes are not text
# moves as it is, and no link of it is read.
class ResourcesIntentSortTest < Plastic::TestCase
  include ResourcesHomes

  Resources = Plastic::Graph::Knowledge::Resources
  PAGE_AT = "#{INTENT}/resources/page.html".freeze

  def setup
    super
    @folder = Plastic::Graph::Knowledge::StoreFolder.new(File.join(@home, "folder"))
    @folder.write("#{INTENT}/plan.md", "# Plan\n")
    @folder.write(PAGE_AT, PAGE)
  end

  def sort(only: nil, reports: nil) = Resources::IntentSort.new(@folder, INTENT, Resources::SortPlan.new(@folder, reports:, only:), reports)

  def test_a_file_that_is_not_text_moves_and_none_of_its_links_is_read_or_rewritten
    found = sort

    assert_includes found.moves.map(&:to_h), { from: PAGE_AT, to: "#{INTENT}/resources/tmp/page.html" }
    assert_equal [[], []], [found.rewrites.map(&:path).grep(/page/), found.changed.grep(/page/)]
  end

  def test_a_file_that_is_not_text_is_named_as_unread
    assert_equal [PAGE_AT], sort.unread
  end

  def test_a_folder_the_call_does_not_repair_names_no_unread_file
    assert_empty sort(only: ["store/2--beta"]).unread
  end

  def test_a_mandatory_report_that_is_not_text_names_no_link_target
    @folder.write("#{INTENT}/resources/output/reports/page.html", PAGE)

    assert_empty sort(reports: Plastic::Graph::Knowledge::Reports.new(mandatory: %w[page.html])).listed_targets
  end
end

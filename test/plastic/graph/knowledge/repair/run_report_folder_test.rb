# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/repair/run"
require_relative "../../../../test_helpers/resources_homes"

# A report built from parts keeps them in a folder of its own below the reports folder, and a links file that lists
# where the reports were published lives at the root of the reports folder.
class RepairRunReportFolderTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  FOLDER = "resources/output/reports"
  REPORT = "#{FOLDER}/study/page.html"
  PARTS = %w[build.rb figures/flow.svg img/shot.png page.md published/page.html review-2026-12-01/review.md links.md].map { |rel| "#{FOLDER}/study/#{rel}" }.freeze
  LINKS = "# Published\n\n| Report | Link |\n| --- | --- |\n| [study](output/reports/study/page.html) | https://example.com/study |\n"

  def folder = Plastic::Graph::Knowledge::StoreFolder.new(store_root)

  def repair(**options) = Plastic::Graph::Knowledge::Repair::Run.new(folder, store_graphs, **options).call

  def record(path)
    store_database.transaction do |batch|
      batch.put(:work_log, { intent_id: "1", position: 1, at: STAMP, phase: "", node: "", session_id: "s", kind: "reported", path:, sha256: "", text: "the page" })
    end
  end

  def at(rel) = File.file?(File.join(store_root, INTENT, rel))

  def read(rel) = File.read(File.join(store_root, INTENT, rel))

  def setup
    super
    write("#{INTENT}/spec.md", "# Spec\n")
    write("#{INTENT}/#{REPORT}", "<p>page</p>\n")
    PARTS.each { |rel| write("#{INTENT}/#{rel}", "part\n") }
  end

  def test_every_file_of_the_folder_of_a_recorded_report_stays_where_it_is
    record(REPORT)
    repair

    assert_equal PARTS, PARTS.select { |rel| at(rel) }
  end

  def test_every_file_of_the_folder_of_a_mandatory_report_stays_where_it_is
    repair(reports: Plastic::Graph::Knowledge::Reports.new(mandatory: %w[study/page.html]))

    assert_equal PARTS, PARTS.select { |rel| at(rel) }
  end

  def test_the_parts_of_a_folder_that_holds_no_listed_report_move_to_tmp
    repair

    assert_equal [false, true], [at("#{FOLDER}/study/build.rb"), at("resources/tmp/study/build.rb")]
  end

  def test_a_folder_beside_the_folder_of_a_report_moves_to_tmp
    record(REPORT)
    write("#{INTENT}/#{FOLDER}/review-2026-12-07/review.md", "# Review\n")
    repair

    assert_equal [false, true], [at("#{FOLDER}/review-2026-12-07/review.md"), at("resources/tmp/review-2026-12-07/review.md")]
  end

  def test_the_parts_of_a_report_at_the_root_of_the_reports_folder_move_to_tmp
    write("#{INTENT}/#{FOLDER}/root.html", "<p>root</p>\n")
    write("#{INTENT}/#{FOLDER}/build.rb", "puts 1\n")
    record("#{FOLDER}/root.html")
    repair

    assert_equal [true, false, true], [at("#{FOLDER}/root.html"), at("#{FOLDER}/build.rb"), at("resources/tmp/build.rb")]
  end

  def test_a_links_file_at_the_root_of_resources_moves_to_the_reports_folder_and_stays_there
    record(REPORT)
    write("#{INTENT}/resources/artifacts--published-links.md", LINKS)
    2.times { repair }

    assert_equal [false, true], [at("resources/artifacts--published-links.md"), at("#{FOLDER}/artifacts--published-links.md")]
    assert_includes read("#{FOLDER}/artifacts--published-links.md"), "[study](study/page.html)"
  end
end

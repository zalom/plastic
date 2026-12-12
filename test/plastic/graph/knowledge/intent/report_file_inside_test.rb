# frozen_string_literal: true

require_relative "../../../../test_helper"
require "tmpdir"
require_relative "../../../../../lib/plastic/graph/knowledge/intent/report_file"
require_relative "../../../../../lib/plastic/graph/knowledge/store_folder"

# ReportFile.inside cuts the intent folder from an absolute path, as the store folder names it or with its links resolved.
class ReportFileInsideTest < Minitest::Test
  Intent = Struct.new(:intent_id, :dir)
  REPORT = "resources/output/reports/a.html"

  # A store folder named through a link: yields the folder, the store root as named, and the real store root.
  def linked_store
    Dir.mktmpdir do |tmp|
      real = File.join(tmp, "real")
      FileUtils.mkdir_p(File.join(real, "store/1--x/resources/output/reports"))
      named = File.join(tmp, "named")
      File.symlink(real, named)
      yield Plastic::Graph::Knowledge::StoreFolder.new(named), named, File.realpath(real)
    end
  end

  def inside(path, folder, dir = "store/1--x") = Plastic::Graph::Knowledge::Intent::ReportFile.inside(Intent.new("1", dir), path, folder).path

  def test_the_path_as_the_store_names_it_loses_the_folder
    linked_store { |folder, named, _real| assert_equal REPORT, inside("#{named}/store/1--x/#{REPORT}", folder) }
  end

  def test_the_path_with_the_links_resolved_loses_the_folder
    linked_store { |folder, _named, real| assert_equal REPORT, inside("#{real}/store/1--x/#{REPORT}", folder) }
  end

  def test_a_path_outside_the_intent_folder_stays_as_given
    linked_store { |folder, _named, real| assert_equal "#{real}/store/1--xy/#{REPORT}", inside("#{real}/store/1--xy/#{REPORT}", folder) }
  end

  def test_a_relative_path_stays_as_given
    linked_store { |folder, _named, _real| assert_equal REPORT, inside(REPORT, folder) }
  end

  def test_an_intent_folder_that_is_gone_still_loses_the_named_start
    linked_store { |folder, named, _real| assert_equal REPORT, inside("#{named}/store/2--gone/#{REPORT}", folder, "store/2--gone") }
  end
end

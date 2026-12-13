# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/repair/run"
require_relative "../../../../test_helpers/resources_homes"

# Files of one intent folder with the same bytes that the layout sends to one target: the repair moves one of them, deletes
# the others with their rows, and the links to each of them point at the target. In the first pair the file directly in
# resources/ sorts first, and in the second it sorts second. The targets of the third pair differ only in letter case, and
# those of the fourth are the NFC and NFD spellings of one name, so each pair names one file on a Mac's default disk, and
# one spelling on every disk.
class RepairRunOneTargetTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  SAME = { "resources/a.md" => "resources/tmp/a.md", "resources/output/a.md" => "resources/tmp/a.md",
           "resources/output/z.md" => "resources/tmp/z.md", "resources/z.md" => "resources/tmp/z.md",
           "resources/B.md" => "resources/tmp/B.md", "resources/output/b.md" => "resources/tmp/B.md",
           "resources/caf\u00E9.md" => "resources/tmp/caf\u00E9.md", "resources/output/cafe\u0301.md" => "resources/tmp/caf\u00E9.md" }.freeze
  BYTES = "# Same\n"

  def folder = Plastic::Graph::Knowledge::StoreFolder.new(store_root)

  def repair = Plastic::Graph::Knowledge::Repair::Run.new(folder, store_graphs).call

  def files = snapshot(File.join(store_root, INTENT))

  # A spec that links to each of `paths`.
  def spec(paths) = "# Spec\n\n#{paths.map { |rel| "[x](#{rel})" }.join(" ")}\n"

  def setup
    super
    write("#{INTENT}/spec.md", spec(SAME.keys))
    SAME.each_key do |rel|
      write("#{INTENT}/#{rel}", BYTES)
      hold_rows(rel, BYTES)
    end
  end

  def test_one_copy_lands_at_each_target
    repair

    assert_equal [[BYTES] * 4, %W[B.md a.md caf\u00E9.md z.md]], [SAME.values.uniq.map { |rel| files[rel] }, Dir.children(File.join(store_root, INTENT, "resources/tmp")).sort]
  end

  def test_no_file_and_no_row_of_the_pairs_stays_at_its_old_place
    repair

    assert_equal [[], []], [SAME.keys & files.keys, SAME.keys & row_paths("documents")]
  end

  def test_the_links_to_each_file_point_at_its_target
    repair

    assert_equal spec(SAME.values).b, files["spec.md"]
  end
end

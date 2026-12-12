# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/repair/run"
require_relative "../../../../test_helpers/resources_homes"

# Files of one intent folder with the same bytes that the layout sends to one target: the repair moves one of them, deletes
# the others with their rows, and the links to each of them point at the target. Of the two pairs, the first has the file
# directly in resources/ sort first and the second has it sort second.
class RepairRunOneTargetTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  SAME = { "resources/a.md" => "resources/tmp/a.md", "resources/output/a.md" => "resources/tmp/a.md",
           "resources/output/z.md" => "resources/tmp/z.md", "resources/z.md" => "resources/tmp/z.md" }.freeze
  BYTES = "# Same\n"

  def folder = Plastic::Graph::Knowledge::StoreFolder.new(store_root)

  def repair = Plastic::Graph::Knowledge::Repair::Run.new(folder, store_graphs).call

  def files = snapshot(File.join(store_root, INTENT))

  def setup
    super
    write("#{INTENT}/spec.md", "# Spec\n\n[a](resources/a.md) [b](resources/output/a.md) [y](resources/output/z.md) [z](resources/z.md)\n")
    SAME.each_key do |rel|
      write("#{INTENT}/#{rel}", BYTES)
      hold_rows(rel, BYTES)
    end
  end

  def test_one_copy_lands_at_each_target
    repair

    assert_equal [BYTES, BYTES], SAME.values.uniq.map { |rel| files[rel] }
  end

  def test_no_file_and_no_row_of_the_pairs_stays_at_its_old_place
    repair

    assert_equal [[], []], [SAME.keys & files.keys, SAME.keys & row_paths("documents")]
  end

  def test_the_links_to_each_file_point_at_its_target
    repair

    assert_equal "# Spec\n\n[a](resources/tmp/a.md) [b](resources/tmp/a.md) [y](resources/tmp/z.md) [z](resources/tmp/z.md)\n", files["spec.md"]
  end
end

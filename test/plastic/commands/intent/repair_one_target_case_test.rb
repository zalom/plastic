# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../test_helpers/resources_homes"
require_relative "../../../../lib/plastic/commands/intent/repair"

# plastic intent repair and its dry run on two files whose targets differ only in letter case. On a disk that ignores
# letter case, as a Mac's does by default, the two targets are one file, so the plan reads them as one target on every
# disk. Beside them, an empty .gitkeep placeholder bound for the target of another file is removed, as before.
class IntentRepairOneTargetCaseTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  UPPER = "resources/A.md"
  LOWER = "resources/output/a.md"
  TARGET = "resources/tmp/A.md"
  ASK = "move all but one of them away, then run plastic intent repair again"

  def setup
    super
    write("#{INTENT}/spec.md", "# Spec\n")
  end

  def repair(*args) = plastic("intent", "repair", "--project", "global", *args, table: Plastic::CLI::TABLE)

  def files = snapshot(File.join(store_root, INTENT))

  def put(upper, lower) = { UPPER => upper, LOWER => lower }.each { |rel, text| write("#{INTENT}/#{rel}", text) }

  def test_files_with_different_bytes_refuse_the_repair_and_its_dry_run_and_nothing_changes
    put("# Upper\n", "# Lower\n")
    before = [files, row_digest]
    results = [repair("1", "--dry-run"), repair("1")]
    line = "plastic: refused, #{INTENT}/#{UPPER} and #{INTENT}/#{LOWER} would move to #{INTENT}/#{TARGET}, and their bytes differ; #{ASK}"

    assert_equal [[3, "", line]] * 2, results.map { |result| [result.code, result.out, result.err.lines(chomp: true).first] }
    assert_equal before, [files, row_digest]
  end

  def test_files_with_the_same_bytes_leave_one_copy
    put("# Same\n", "# Same\n")
    result = repair("1")

    assert_equal [0, "", ["A.md"], "# Same\n"], [result.code, result.err, Dir.children(File.join(store_root, INTENT, "resources/tmp")), files[TARGET]]
  end

  def test_an_empty_placeholder_beside_a_full_one_for_one_target_is_removed_and_the_full_one_moves
    write("#{INTENT}/resources/.gitkeep", "")
    write("#{INTENT}/resources/output/.gitkeep", "keep\n")
    result = repair("1")

    assert_equal [0, "", "keep\n", []], [result.code, result.err, files["resources/output/files/.gitkeep"], %w[resources/.gitkeep resources/output/.gitkeep] & files.keys]
  end
end

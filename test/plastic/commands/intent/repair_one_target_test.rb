# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../test_helpers/resources_homes"
require_relative "../../../../lib/plastic/commands/intent/repair"

# plastic intent repair and its dry run on an intent folder where two files would move to one target. Files with different
# bytes refuse the call with exit 3 before anything changes, and the refusal names every such pair, whichever file of
# a pair sorts first. Files with the same bytes leave one copy at the target.
class IntentRepairOneTargetTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  # Each pair of files that the layout sends to one target, and that target, in the order of the refusal. In the first
  # pair the file directly in resources/ sorts first, the second is a pair of links files, and in the third the file
  # directly in resources/ sorts second.
  PAIRS = {
    %w[resources/a.md resources/output/a.md] => "resources/tmp/a.md",
    %w[resources/links.md resources/output/links.md] => "resources/output/reports/links.md",
    %w[resources/output/z.md resources/z.md] => "resources/tmp/z.md"
  }.freeze
  SOURCES = PAIRS.keys.flatten.freeze
  ASK = "move all but one of them away, then run plastic intent repair again"

  def setup
    super
    write("#{INTENT}/spec.md", "# Spec\n")
  end

  def repair(*args) = plastic("intent", "repair", "--project", "global", *args, table: Plastic::CLI::TABLE)

  def put_pairs(&bytes) = PAIRS.each_key { |pair| pair.each_with_index { |rel, index| write("#{INTENT}/#{rel}", bytes.call(index)) } }

  def refusals = PAIRS.map { |(first, second), target| "#{INTENT}/#{first} and #{INTENT}/#{second} would move to #{INTENT}/#{target}, and their bytes differ; #{ASK}" }

  def state = [snapshot(File.join(store_root, INTENT)), row_digest]

  def test_the_dry_run_refuses_files_with_different_bytes_for_one_target_and_names_every_pair
    put_pairs { |index| "# Copy #{index}\n" }
    before = state
    result = repair("1", "--dry-run")

    assert_equal [3, "", before], [result.code, result.out, state]
    assert_equal ["plastic: refused, #{refusals.first}", *refusals.drop(1)], result.err.lines(chomp: true).first(PAIRS.size)
  end

  def test_the_repair_refuses_files_with_different_bytes_for_one_target_and_changes_nothing
    put_pairs { |index| "# Copy #{index}\n" }
    before = state
    result = repair("1")

    assert_equal [3, "", before], [result.code, result.out, state]
    assert_equal ["plastic: refused, #{refusals.first}", *refusals.drop(1)], result.err.lines(chomp: true).first(PAIRS.size)
  end

  def test_the_dry_run_lists_both_moves_of_files_with_the_same_bytes
    put_pairs { "# Same\n" }
    result = repair("1", "--dry-run")

    moves = PAIRS.flat_map { |pair, target| pair.map { |rel| "#{rel} to #{target}" } }

    assert_equal [0, "", moves], [result.code, result.err, moves.select { |move| result.out.include?(move) }]
  end

  def test_the_repair_leaves_one_copy_of_files_with_the_same_bytes_at_each_target
    put_pairs { "# Same\n" }
    result = repair("1")
    files = snapshot(File.join(store_root, INTENT))

    assert_equal [0, ""], [result.code, result.err]
    assert_equal [["# Same\n"] * 3, []], [PAIRS.values.map { |rel| files[rel] }, SOURCES & files.keys]
  end
end

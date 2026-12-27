# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../test_helpers/resources_homes"
require_relative "../../../../lib/plastic/commands/intent/repair"

# plastic intent repair and its dry run on two files whose targets name one file on a Mac's default disk: they differ only
# in letter case, they are the NFC and NFD spellings of one name, or they hold one letter with two combining marks in
# another order and case, as j with caron and dot below does. The plan reads such targets as one target on every disk.
# Beside them, an empty .gitkeep placeholder bound for the target of another file is removed, as before.
class IntentRepairOneTargetCaseTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  # Each pair: the two files, and the one target, spelled as the first file's target.
  PAIRS = { case: %w[resources/A.md resources/output/a.md resources/tmp/A.md],
            form: %W[resources/caf\u00E9.md resources/output/cafe\u0301.md resources/tmp/caf\u00E9.md],
            marks: %W[resources/output/J\u0323\u030C.md resources/\u01F0\u0323.md resources/tmp/J\u0323\u030C.md] }.freeze
  ASK = "move all but one of them away, then run plastic intent repair again"

  def setup
    super
    write("#{INTENT}/spec.md", "# Spec\n")
  end

  def repair(*args) = plastic("intent", "repair", "--project", "global", *args, table: Plastic::CLI::TABLE)

  def files = snapshot(File.join(store_root, INTENT))

  def put(pair, first, second) = PAIRS.fetch(pair).first(2).zip([first, second]).each { |rel, text| write("#{INTENT}/#{rel}", text) }

  # The exit code, the output and the first line of the errors of `result`.
  def outcome(result) = [result.code, result.out, result.err.lines(chomp: true).first]

  # The first line of the refusal for `pair`.
  def refusal(pair)
    one, two, target = PAIRS.fetch(pair).map { |rel| "#{INTENT}/#{rel}" }
    "plastic: refused, #{one} and #{two} would move to #{target}, and their bytes differ; #{ASK}"
  end

  def refused(pair)
    put(pair, "# First\n", "# Second\n")
    before = [files, row_digest]
    results = [repair("1", "--dry-run"), repair("1")]

    assert_equal [[3, "", refusal(pair)]] * 2, results.map { |result| outcome(result) }
    assert_equal before, [files, row_digest]
  end

  def one_copy(pair)
    put(pair, "# Same\n", "# Same\n")
    result = repair("1")
    target = PAIRS.fetch(pair).last

    assert_equal [0, "", [File.basename(target)], "# Same\n"], [result.code, result.err, Dir.children(File.join(store_root, INTENT, "resources/tmp")), files[target]]
  end

  def test_files_whose_targets_differ_in_letter_case_with_different_bytes_refuse_and_nothing_changes = refused(:case)

  def test_files_whose_targets_differ_in_letter_case_with_the_same_bytes_leave_one_copy = one_copy(:case)

  def test_files_whose_targets_are_nfc_and_nfd_spellings_with_different_bytes_refuse_and_nothing_changes = refused(:form)

  def test_files_whose_targets_are_nfc_and_nfd_spellings_with_the_same_bytes_leave_one_copy = one_copy(:form)

  def test_files_whose_targets_hold_one_letter_with_two_marks_in_another_order_with_different_bytes_refuse = refused(:marks)

  def test_an_empty_placeholder_beside_a_full_one_for_one_target_is_removed_and_the_full_one_moves
    write("#{INTENT}/resources/.gitkeep", "")
    write("#{INTENT}/resources/output/.gitkeep", "keep\n")
    result = repair("1")

    assert_equal [0, "", "keep\n", []], [result.code, result.err, files["resources/output/files/.gitkeep"], %w[resources/.gitkeep resources/output/.gitkeep] & files.keys]
  end
end

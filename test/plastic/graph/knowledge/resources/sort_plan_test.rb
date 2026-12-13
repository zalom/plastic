# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/resources/sort_plan"
require_relative "../../../../test_helpers/resources_homes"

class ResourcesSortPlanTest < Plastic::TestCase
  include ResourcesHomes

  SortPlan = Plastic::Graph::Knowledge::Resources::SortPlan

  def setup
    super
    @folder = Plastic::Graph::Knowledge::StoreFolder.new(File.join(@home, "folder"))
  end

  def put(files) = files.each { |rel, text| @folder.write("#{INTENT}/#{rel}", text) }

  def test_plans_the_moves_of_a_store_in_the_old_layout
    put(OLD_FILES)
    plan = SortPlan.new(@folder)

    assert_equal MOVES.to_a.map { |from, to| ["#{INTENT}/#{from}", "#{INTENT}/#{to}"] }.sort, plan.moves.map { |move| [move.from, move.to] }.sort
    refute_predicate plan, :empty?
  end

  def test_a_sorted_store_has_an_empty_plan
    put(MOVES.values.to_h { |rel| [rel, "x\n"] }.merge("spec.md" => "# Spec\n"))

    assert_predicate SortPlan.new(@folder), :empty?
  end

  def test_a_target_with_other_bytes_is_refused
    put("reviews/r1.md" => "old\n", "resources/tmp/reviews/r1.md" => "other\n")
    error = assert_raises(Plastic::Refused) { SortPlan.new(@folder).moves }

    assert_includes error.message, "#{INTENT}/resources/tmp/reviews/r1.md"
  end

  def refusal = assert_raises(Plastic::Refused) { SortPlan.new(@folder).moves }.message

  def shared(first, second, target) = "#{INTENT}/#{first} and #{INTENT}/#{second} would move to #{INTENT}/#{target}, and their bytes differ"

  def test_two_files_with_different_bytes_for_one_target_are_refused_when_the_file_in_resources_sorts_first
    put("resources/a.md" => "one\n", "resources/output/a.md" => "two\n")

    assert_includes refusal, shared("resources/a.md", "resources/output/a.md", "resources/tmp/a.md")
  end

  def test_two_files_with_different_bytes_for_one_target_are_refused_when_the_file_in_resources_sorts_second
    put("resources/output/z.md" => "one\n", "resources/z.md" => "two\n")

    assert_includes refusal, shared("resources/output/z.md", "resources/z.md", "resources/tmp/z.md")
  end

  def test_two_links_files_with_different_bytes_are_refused
    put("resources/links.md" => "one\n", "resources/output/links.md" => "two\n")

    assert_includes refusal, shared("resources/links.md", "resources/output/links.md", "resources/output/reports/links.md")
  end

  def test_the_refusal_names_every_conflict_one_per_line
    put("resources/a.md" => "one\n", "resources/output/a.md" => "two\n", "resources/output/z.md" => "one\n", "resources/z.md" => "two\n",
      "reviews/r1.md" => "old\n", "resources/tmp/reviews/r1.md" => "other\n")

    assert_equal ["#{INTENT}/resources/a.md", "#{INTENT}/resources/output/z.md", "#{INTENT}/resources/tmp/reviews/r1.md"],
      refusal.lines(chomp: true).map { |line| line.split.first }
  end

  def test_two_files_with_the_same_bytes_for_one_target_are_both_planned
    put("resources/a.md" => "same\n", "resources/output/a.md" => "same\n")

    assert_equal ["#{INTENT}/resources/tmp/a.md"] * 2, SortPlan.new(@folder).moves.map(&:to)
  end

  def test_two_files_with_different_bytes_whose_targets_differ_only_in_letter_case_are_refused
    put("resources/A.md" => "one\n", "resources/output/a.md" => "two\n")

    assert_includes refusal, shared("resources/A.md", "resources/output/a.md", "resources/tmp/A.md")
  end

  def test_targets_that_differ_only_in_letter_case_take_the_spelling_of_the_first
    put("resources/A.md" => "same\n", "resources/output/a.md" => "same\n")

    assert_equal ["#{INTENT}/resources/tmp/A.md"] * 2, SortPlan.new(@folder).moves.map(&:to)
  end

  def test_a_target_takes_the_spelling_of_a_file_that_stays_and_differs_from_it_only_in_letter_case
    put("resources/A.md" => "one\n", "resources/tmp/a.md" => "other\n")

    assert_includes refusal, "#{INTENT}/resources/tmp/a.md already holds other bytes than #{INTENT}/resources/A.md"
  end

  def test_a_target_with_the_same_bytes_is_a_move_that_replaces_it
    put("reviews/r1.md" => "same\n", "resources/tmp/reviews/r1.md" => "same\n")

    assert_equal ["#{INTENT}/reviews/r1.md"], SortPlan.new(@folder).moves.map(&:from)
  end

  def test_the_links_of_the_moved_files_are_rewritten_and_the_ones_that_never_resolved_are_named
    put(OLD_FILES)
    plan = SortPlan.new(@folder)

    assert_equal ["#{INTENT}/resources/notes.md: missing.md"], plan.unresolved
    assert_equal %w[reviews/r1.md resources/notes.md spec.md].map { |rel| "#{INTENT}/#{MOVES.fetch(rel, rel)}" }.sort, plan.rewrites.map(&:path).sort
  end

  def test_the_files_that_are_not_text_of_every_folder_it_moves_are_named_as_unread
    put(OLD_FILES.merge("resources/page.html" => PAGE))
    @folder.write("store/2--b/notes/cache.md", CACHE)

    assert_equal ["#{INTENT}/resources/page.html", "store/2--b/notes/cache.md"], SortPlan.new(@folder).unread
  end

  def test_links_that_leave_the_intent_folder_are_recomputed
    put(OLD_FILES.merge("reviews/r1.md" => "[o](../../2--b/spec.md) [m](../../2--b/reviews/r2.md)\n"))
    @folder.write("store/2--b/spec.md", "# B\n")
    @folder.write("store/2--b/reviews/r2.md", "# R2\n")
    plan = SortPlan.new(@folder)
    written = plan.rewrites.find { |rewrite| rewrite.path == "#{INTENT}/resources/tmp/reviews/r1.md" }

    assert_equal ["[o](../../../../2--b/spec.md) [m](../../../../2--b/resources/tmp/reviews/r2.md)\n", []], [written.text, plan.unresolved.grep(/r1/)]
  end
end

# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/store_folder"
require_relative "../../../../../lib/plastic/graph/knowledge/resources/conflicts"

# The conflicts of the moves of a repair: files with different bytes that would move to one target, and a target on disk
# that holds other bytes than the file that would move onto it. Each conflict is one line of the refusal.
class KnowledgeResourcesConflictsTest < Plastic::TestCase
  Resources = Plastic::Graph::Knowledge::Resources
  DIR = "store/1--alpha"
  TARGET = "#{DIR}/resources/tmp/a.md"
  FIRST = "#{DIR}/resources/a.md"
  SECOND = "#{DIR}/resources/output/a.md"
  ASK = "move all but one of them away, then run plastic intent repair again"

  def setup
    super
    @folder = Plastic::Graph::Knowledge::StoreFolder.new(File.join(@home, "folder"))
  end

  def put(files) = files.each { |rel, text| @folder.write(rel, text) }

  def moves(*froms, to: TARGET) = froms.map { |from| Resources::Move.new(from, to) }

  def refusals(moves) = Resources::Conflicts.new(@folder, moves).refusals

  def test_files_with_different_bytes_that_would_move_to_one_target_are_one_line_in_either_order
    put(FIRST => "one\n", SECOND => "two\n")
    line = "#{FIRST} and #{SECOND} would move to #{TARGET}, and their bytes differ; #{ASK}"

    assert_equal [[line], [line]], [refusals(moves(FIRST, SECOND)), refusals(moves(SECOND, FIRST))]
  end

  def test_three_files_with_different_bytes_are_named_in_one_line
    third = "#{DIR}/resources/output/reports/a.md"
    put(FIRST => "one\n", SECOND => "one\n", third => "three\n")

    assert_equal ["#{FIRST}, #{SECOND} and #{third} would move to #{TARGET}, and their bytes differ; #{ASK}"], refusals(moves(third, SECOND, FIRST))
  end

  def test_files_with_the_same_bytes_that_would_move_to_one_target_are_no_conflict
    put(FIRST => "same\n", SECOND => "same\n")

    assert_empty refusals(moves(FIRST, SECOND))
  end

  def test_an_empty_placeholder_is_left_out_of_the_check
    empty = "#{DIR}/resources/.gitkeep"
    full = "#{DIR}/resources/output/.gitkeep"
    put(empty => "", full => "keep\n")

    assert_empty refusals(moves(empty, full, to: "#{DIR}/resources/output/files/.gitkeep"))
  end

  def test_a_target_on_disk_with_other_bytes_is_the_line_of_its_move
    put(FIRST => "one\n", TARGET => "other\n")
    move = Resources::Move.new(FIRST, TARGET)

    assert_equal [move.refusal], refusals([move])
  end

  def test_every_conflict_of_the_moves_is_a_line_of_its_own
    links = "#{DIR}/resources/output/reports/links.md"
    put(FIRST => "one\n", SECOND => "two\n", "#{DIR}/resources/links.md" => "L1\n", "#{DIR}/resources/output/links.md" => "L2\n",
      "#{DIR}/reviews/r1.md" => "old\n", "#{DIR}/resources/tmp/reviews/r1.md" => "other\n")
    onto_disk = Resources::Move.new("#{DIR}/reviews/r1.md", "#{DIR}/resources/tmp/reviews/r1.md")
    all = [*moves(FIRST, SECOND), *moves("#{DIR}/resources/links.md", "#{DIR}/resources/output/links.md", to: links), onto_disk]

    assert_equal ["#{FIRST} and #{SECOND} would move to #{TARGET}, and their bytes differ; #{ASK}",
      "#{DIR}/resources/links.md and #{DIR}/resources/output/links.md would move to #{links}, and their bytes differ; #{ASK}", onto_disk.refusal], refusals(all)
  end
end

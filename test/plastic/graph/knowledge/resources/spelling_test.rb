# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/resources/spelling"

# One spelling for the paths that differ only in letter case: the first of them given.
class KnowledgeResourcesSpellingTest < Plastic::TestCase
  Spelling = Plastic::Graph::Knowledge::Resources::Spelling

  def test_a_path_takes_the_spelling_of_the_first_given_path_that_differs_from_it_only_in_letter_case
    spelling = Spelling.new(%w[resources/tmp/A.md resources/tmp/a.md resources/tmp/b.md])

    assert_equal %w[resources/tmp/A.md resources/tmp/A.md resources/tmp/b.md], %w[resources/tmp/a.md resources/tmp/A.md resources/tmp/B.md].map { |path| spelling.of(path) }
  end

  def test_a_path_that_no_given_path_matches_keeps_its_spelling
    assert_equal "resources/tmp/C.md", Spelling.new(%w[resources/tmp/a.md]).of("resources/tmp/C.md")
  end

  def test_a_path_whose_bytes_are_not_valid_in_its_encoding_is_its_own_key
    path = (+"resources/\xFF.md").force_encoding(Encoding::UTF_8)

    assert_equal path, Spelling.key(path)
  end
end

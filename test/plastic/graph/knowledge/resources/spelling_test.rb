# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/graph/knowledge/resources/spelling"

# One spelling for the paths that name one file on a Mac's default disk: the first of them given. They differ in letter
# case, in Unicode normalization, in the order of their combining marks or under Unicode's full case rules.
class KnowledgeResourcesSpellingTest < Plastic::TestCase
  Spelling = Plastic::Graph::Knowledge::Resources::Spelling

  NFC = "resources/tmp/caf\u00E9.md"
  NFD = "resources/tmp/cafe\u0301.md"

  def test_a_path_takes_the_spelling_of_the_first_given_path_that_differs_from_it_only_in_letter_case
    spelling = Spelling.new(%w[resources/tmp/A.md resources/tmp/a.md resources/tmp/b.md])

    assert_equal %w[resources/tmp/A.md resources/tmp/A.md resources/tmp/b.md], %w[resources/tmp/a.md resources/tmp/A.md resources/tmp/B.md].map { |path| spelling.of(path) }
  end

  def test_a_path_that_no_given_path_matches_keeps_its_spelling
    assert_equal "resources/tmp/C.md", Spelling.new(%w[resources/tmp/a.md]).of("resources/tmp/C.md")
  end

  def test_the_nfc_and_nfd_spellings_of_a_name_are_one_path
    assert_equal [NFD, NFC], [Spelling.new([NFD]).of(NFC), Spelling.new([NFC]).of(NFD)]
  end

  def test_capital_and_final_sigma_and_sharp_s_against_ss_are_one_path
    spelling = Spelling.new(%W[resources/tmp/\u03A3.md resources/tmp/STRASSE.md])

    assert_equal %W[resources/tmp/\u03A3.md resources/tmp/STRASSE.md], %W[resources/tmp/\u03C2.md resources/tmp/stra\u00DFe.md].map { |path| spelling.of(path) }
  end

  def test_a_letter_with_two_marks_in_either_order_and_either_case_is_one_path
    assert_equal "resources/tmp/\u01F0\u0323.md", Spelling.new(["resources/tmp/\u01F0\u0323.md"]).of("resources/tmp/J\u0323\u030C.md")
  end

  def test_a_path_is_read_as_utf8_whatever_encoding_it_is_labelled_with
    assert_equal NFC, Spelling.new([NFC]).of(NFD.b)
  end

  def test_a_path_whose_bytes_are_not_valid_utf8_is_its_own_key_byte_for_byte
    invalid = "resources/tmp/\xFF.md".b
    spelling = Spelling.new([invalid.dup.force_encoding(Encoding::UTF_8)])

    assert_equal [invalid, "resources/tmp/\xFE.md".b], [spelling.of(invalid).b, spelling.of("resources/tmp/\xFE.md".b)]
  end
end

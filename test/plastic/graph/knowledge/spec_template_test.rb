# frozen_string_literal: true

require_relative "../../../test_helper"

class SpecTemplateTest < Plastic::TestCase
  Template = Plastic::Graph::Knowledge::SpecTemplate

  def untouched?(text) = Template.untouched?(text.lines.map(&:chomp))

  def test_the_template_an_older_intent_new_wrote_is_untouched
    assert untouched?(UNWRITTEN_SPEC)
  end

  def test_a_heading_with_written_words_is_still_a_line_the_template_writes
    assert untouched?(UNWRITTEN_SPEC.sub("# Spec: <intent name>", "# Spec: Ship the brief"))
  end

  def test_one_written_line_makes_the_spec_written
    refute untouched?(UNWRITTEN_SPEC.sub("(the chosen approach, in prose)", "Read the template as unwritten."))
  end

  def test_the_template_lines_without_the_marker_are_written
    refute untouched?(UNWRITTEN_SPEC.sub("#{Template::MARKER}\n", ""))
  end

  def test_the_marker_after_the_first_three_lines_is_text
    refute untouched?("# Spec\n\n## Goals\n#{Template::MARKER}\n")
  end

  def test_no_lines_are_not_the_template
    refute Template.untouched?([])
  end
end

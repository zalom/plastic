# frozen_string_literal: true

require "optparse"
require_relative "../../../test_helper"

class CommandOptionTest < Plastic::TestCase
  def option(repeatable: false, required: false)
    Plastic::CLI::Command::Option.new(name: :tag, switch: "--tag TAG", text: "a tag", default: repeatable ? [] : nil, repeatable:, required:)
  end

  def parse(option, argv)
    values = { tag: option.default }
    parser = OptionParser.new
    option.add_to(parser, values, {})
    parser.parse(argv)
    values[:tag]
  end

  def flag = Plastic::CLI::Command::Option.new(name: :tag, switch: "--tag", text: "a flag", default: false, repeatable: false, required: false)

  def test_the_usage_brackets_an_optional_switch_only
    assert_equal ["[--tag TAG]", "--tag TAG"], [option.usage, option(required: true).usage]
  end

  def test_a_short_and_a_long_form_written_with_a_comma_set_the_same_value
    spelled = Plastic::CLI::Command::Option.new(name: :tag, switch: "-t, --tag TAG", text: "a tag", default: nil, repeatable: false, required: false)

    assert_equal %w[a b], [parse(spelled, %w[-t a]), parse(spelled, %w[--tag b])]
  end

  def test_a_switch_given_a_second_value_is_a_usage_error_that_names_both_values
    error = assert_raises(Plastic::Usage) { parse(option, %w[--tag a --tag b]) }

    assert_equal '--tag takes one value, and this call gives two: "a" and "b"; give it once, or run the command once for each value', error.message
  end

  def test_a_switch_given_a_value_and_then_none_names_the_missing_value_in_words
    optional = Plastic::CLI::Command::Option.new(name: :tag, switch: "--tag [TAG]", text: "a tag", default: false, repeatable: false, required: false)

    error = assert_raises(Plastic::Usage) { parse(optional, %w[--tag a --tag]) }

    assert_equal '--tag takes one value, and this call gives two: "a" and no value; give it once, or run the command once for each value', error.message
  end

  def test_a_short_and_a_long_form_given_two_values_are_a_usage_error
    spelled = Plastic::CLI::Command::Option.new(name: :tag, switch: "-t, --tag TAG", text: "a tag", default: nil, repeatable: false, required: false)

    assert_raises(Plastic::Usage) { parse(spelled, %w[-t a --tag b]) }
  end

  def test_a_switch_given_the_same_value_twice_keeps_it
    assert_equal "a", parse(option, %w[--tag a --tag a])
  end

  def test_a_flag_given_twice_is_set
    assert parse(flag, %w[--tag --tag])
  end

  def test_a_repeatable_switch_keeps_every_value
    assert_equal %w[a b], parse(option(repeatable: true), %w[--tag a --tag b])
  end

  def test_a_repeatable_switch_leaves_its_default_list_empty
    repeatable = option(repeatable: true)
    parse(repeatable, %w[--tag a])

    assert_empty repeatable.default
  end
end

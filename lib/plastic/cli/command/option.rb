# frozen_string_literal: true

require_relative "../../errors"

module Plastic
  class CLI
    class Command
      # One switch a command takes, such as --dir DIR, and its value when the
      # call leaves it out. A required switch has no such value: the call must
      # give it.
      Option = Data.define(:name, :switch, :text, :default, :repeatable, :required) do
        def usage = required ? switch : "[#{switch}]"

        # Teaches `parser` this switch; a switch written "-e, --eval CODE" is a short and a long form of one; its value lands in `values`. A
        # repeatable option appends each occurrence instead of replacing it,
        # into a new array each time: `values[name]` starts as this Option's
        # one shared `default` array, and appending in place would pollute
        # every later call with every earlier call's values. `given` holds the
        # values one parse has read so far, so a second, different value is refused.
        def add_to(parser, values, given)
          parser.on(*switch.split(", "), text) { |value| values[name] = repeatable ? values[name] + [value] : once(given, value) }
        end

        private

        # The long form of the switch, such as --eval for "-e, --eval CODE".
        def long_form = switch.split(", ").last.split.first

        # The one value of a switch that takes one. A second, different value
        # is a usage error, so no value is dropped without a word; the same
        # value again, such as a flag given twice, drops nothing.
        def once(given, value)
          first = given.fetch(name, value)
          raise Usage, two_values(first, value) unless first == value

          given[name] = value
        end

        def two_values(first, second)
          "#{long_form} takes one value, and this call gives two: #{shown(first)} and #{shown(second)}; " \
            "give it once, or run the command once for each value"
        end

        # A value in quotes; a switch given with no value, such as a bare --overwrite, is said so in words.
        def shown(value) = value.nil? ? "no value" : value.inspect
      end
    end
  end
end

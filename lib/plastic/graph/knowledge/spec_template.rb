# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      # Tells the spec template that an older plastic intent new wrote into every new intent while it is untouched:
      # its placeholder marker in the first lines, and no line but the ones the template writes. A spec that keeps the
      # marker and holds one written line is written, and the marker quoted further down is text.
      module SpecTemplate
        MARKER = "<!-- plastic:placeholder -->"
        HEAD = 3
        # The lines the template writes besides its headings, with the alternatives line in both of its spellings.
        LINES = ["", MARKER, "(the problem, stated as a problem, not a solution)", "(the chosen approach, in prose)", "- ...",
          "- [ ] ...", "- <alternative>: not chosen because ...", "- <alternative> — not chosen because ...", "None"].freeze
        HEADING = /\A\#{1,6} /

        module_function

        # Whether the lines of a spec.md are the template, untouched.
        def untouched?(lines)
          stripped = lines.map(&:strip)
          stripped.first(HEAD).include?(MARKER) && stripped.all? { |line| template_line?(line) }
        end

        def template_line?(line) = LINES.include?(line) || line.match?(HEADING)
      end
    end
  end
end

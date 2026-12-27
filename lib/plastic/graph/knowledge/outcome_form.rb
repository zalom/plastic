# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      # The form a Verification line must take to count: a word that does not deny it, the parts of its label filled in.
      module OutcomeForm
        NEGATIVE = %r{\A(?:\z|(?:no|not|none|pending|n/a|tbd|false|rejected|awaiting|waiting|requested|changes|declined|denied|never|unapproved)[[:punct:]]*(?:\s|\z))}i
        # The marks a person writes before a word in Markdown or plain text, and the spaces between them, read past before
        # the first word is judged. Every Unicode white space counts, such as a non-breaking or an ideographic space.
        MARKS = /\A[[:space:]\x60"'(\[{_~“‘«<>\\\-–—]+/
        FORMS = {
          "Merged" => /\A(?:\S+ +into +)?\S+ +at +(?:\D*\d|\x60?\h{7,40}\b)/,
          "Committed" => /\A\S+ +at +\x60?\h{7,40}\x60?(?![\w#])/,
          "Delivered" => %r{\A\x60?(resources/output/[^\s\x60]+)\x60? +because +\S},
          "Approved" => /\A(?:by +)?\S.*? +on +\d{4}-\d{2}-\d{2}(?!\d)/,
          "Abandoned" => /\A(?:superseded +by +intent +\d+\b|dropped +because +\S)/i
        }.freeze
        SHOWN = {
          "Merged" => "Merged: <branch> into <base> at <commit or pull request>",
          "Committed" => "Committed: <branch> at <commit>",
          "Delivered" => "Delivered: resources/output/<path> because <reason>",
          "Approved" => "Approved: <person> on <YYYY-MM-DD>",
          "Pull request" => "Pull request: <link or number>",
          "Abandoned" => ["Abandoned: superseded by intent <id>", "Abandoned: dropped because <reason>"]
        }.freeze
        PLACEHOLDER = /<(?:branch|base|commit or pull request|commit|path|reason|person|YYYY-MM-DD|id)>/

        def self.in_form?(label, value)
          words = value.sub(MARKS, "")
          !NEGATIVE.match?(words) && !labelled?(label, words) && FORMS.fetch(label).match?(value) && !PLACEHOLDER.match?(value)
        end

        # Whether plastic intent note writes `value` as a line of `label`. It takes the form outcome.md is read in, and a
        # Merged note also starts with its branch; an older line that names only the base still counts when it is read.
        def self.note_in_form?(label, value) = in_form?(label, value) && (label != "Merged" || value.match?(/\A\S+ +into +\S/))

        # Text that opens with its own label word, such as 'Approved: the owner on <date>', 'Approved by the owner on
        # <date>' or 'Approved - the owner on <date>', is out of form, because the note command writes the label itself.
        # The word opens the text unless the character after it continues a name: a letter or a digit, or a run of
        # hyphens, underscores, dots or slashes that a letter or a digit follows. So the branches merged-fix,
        # merged_code_paths, merged.v2 and committed/v2 do not open with it, and a closing mark, a comma, a dash, a space,
        # a colon or the end of the text does.
        def self.labelled?(label, words) = words.match?(/\A#{Regexp.escape(label)}(?![[:alnum:]]|[-_.\/]+[[:alnum:]])/i)
        private_class_method :labelled?

        def self.shown(label) = Array(SHOWN.fetch(label)).first

        def self.formed?(label) = FORMS.key?(label)

        # The text as outcome.md is read: every asterisk, the Markdown mark of bold and italic, deleted. The note check
        # and the reader of outcome.md both read a line through it, so they judge it the same way.
        def self.unmarked(text) = text.delete("*")

        # Every form of the line, as a line of outcome.md holds it, quoted and joined by or.
        def self.shown_forms(label) = Array(SHOWN.fetch(label)).map { |form| "'#{form}'" }.join(" or ")

        # Every form of the text that plastic intent note takes, without the label it writes itself, quoted and
        # joined by or.
        def self.text_forms(label) = texts(label).map { |text| "'#{text}'" }.join(" or ")

        # The commands that write the line of `label` in each of its forms, joined by or.
        def self.note_commands(label, intent_id)
          kind = label.include?(" ") ? "'#{label}'" : label
          texts(label).map { |text| "plastic intent note #{intent_id} '#{text}' --kind #{kind}" }.join(" or ")
        end

        def self.texts(label) = Array(SHOWN.fetch(label)).map { |form| form.delete_prefix("#{label}: ") }
        private_class_method :texts

        # The path a Delivered line in its form names, read without its code marks, else nil.
        def self.delivered_path(value) = value[FORMS.fetch("Delivered"), 1]
      end
    end
  end
end

# frozen_string_literal: true

module Plastic
  module Hooks
    # The pieces of one shell word, read from the scanner of the lexer that includes this module: quotes and escapes
    # removed, a parameter expansion kept as it is written, and a command substitution kept as its text, with $() in the
    # word in its place, marked so that a $() written in a quoted text is not taken for it. The text inside $(...) is
    # read by the lexer as commands, so a quote, a comment or a here-document body in it does not end it early.
    module ShellPieces
      # A word with its quotes removed; the texts of the command substitutions it holds; the texts of those whose
      # output stands in the word as $(), in order; and whether the shell splits the word into words when it expands
      # it, as it does for a variable or a substitution outside quotes.
      Word = Data.define(:text, :inner, :substituted, :split)

      PIECES = {
        /'([^']*)('?)/ => :captured, /\$'((?:\\.|[^'\\])*)('?)/m => :ansi, /"/ => :quoted, /\$\(\(/ => :arithmetic,
        /\$\(|`/ => :substitution, /\$\{/ => :parameter, /\\(.)/m => :escaped,
        /[^ \t\n;&|()<>'"`\\$]+|[$\\]/ => :matched
      }.freeze
      QUOTED = {
        /\\(["\\$`\n])/ => :escaped, /\$\(\(/ => :arithmetic, /\$\(|`/ => :substitution, /\$\{/ => :parameter,
        /[^"\\$`]+|[\\$]/ => :matched
      }.freeze
      # The inside of ${...}: a quote, an escape, a nested expansion, or any other text up to the brace that ends it.
      PARAMETER = {
        /\\(.)/m => :escaped, /'([^']*)('?)/ => :captured, /"/ => :quoted, /\$\(\(/ => :arithmetic,
        /\$\(|`/ => :substitution, /\$\{/ => :parameter, /[^}\\'"$`]+|\$/ => :matched
      }.freeze
      # A text the shell expands but does not split into words: the body of a here-document or the inside of $((...)).
      EXPANDED = {
        /\\([\\$`])/ => :escaped, /\$\(\(/ => :arithmetic, /\$\(|`/ => :substitution, /\$\{/ => :parameter,
        /[^\\$`]+|[\\$]/ => :matched
      }.freeze
      # A character no command line holds, which marks what stands for a substitution, so that a $() written in a
      # script is not taken for one.
      MARK = "\u0001"
      # What stands in a word for a command substitution and for an arithmetic expansion.
      SUBSTITUTED = "$(#{MARK})".freeze
      # What stands in a word for a quote or a backquote that is never closed, which hides what follows it.
      UNCLOSED = "\u0002"
      ARITHMETIC = "$((#{MARK}))".freeze

      private

      # A Word of the pieces read up to the end of the text, or up to where the block says the word ends.
      def pieces(kinds, splitting: false)
        @text = +""
        @inner = []
        @substituted = []
        @splitting = splitting
        @split = false
        piece(kinds) until @scanner.eos? || yield
        Word.new(text: @text, inner: @inner, substituted: @substituted, split: @split)
      end

      def piece(kinds) = send(kinds.find { |pattern, _| @scanner.scan(pattern) }.last)

      def captured
        @text << @scanner[1]
        @text << UNCLOSED if @scanner[2].empty?
      end

      # An escaped character as itself; an escaped newline joins two lines.
      def escaped = @text << @scanner[1].delete("\n")

      # The text of $'...'. An escape in it is not decoded: the word stands for text the guard cannot read, so a
      # script it gives is unread.
      def ansi
        text = @scanner[1]
        @text << text.gsub(/\\(.)/m, '\1')
        @text << UNCLOSED if @scanner[2].empty?
        return unless text.include?("\\")

        @substituted << MARK
        @text << SUBSTITUTED
      end

      def matched
        text = @scanner.matched
        @split ||= @splitting && text == "$"
        @text << text
      end

      def quoted
        splitting = @splitting
        @splitting = false
        closed = false
        piece(QUOTED) until @scanner.eos? || (closed = @scanner.skip(/"/))
        @text << UNCLOSED unless closed
        @splitting = splitting
      end

      def arithmetic
        @inner.concat(self.class.substitutions(balanced.tap { @scanner.skip(/\)/) }))
        @text << ARITHMETIC
      end

      # A parameter expansion, ${...}, kept in the word as it is written, with the command substitutions inside it.
      def parameter
        @split ||= @splitting
        @text << "${"
        piece(PARAMETER) until @scanner.eos? || @scanner.skip(/\}/)
        @text << "}"
      end

      def substitution
        text = (@scanner.matched == "`") ? backquoted : balanced
        @split ||= @splitting
        @inner << text
        @substituted << text
        @text << SUBSTITUTED
      end

      def backquoted
        text = @scanner.scan(/(?:\\.|[^`\\])*/m)
        @text << UNCLOSED unless @scanner.skip(/`/)
        text.gsub(/\\([`\\$])/, '\1')
      end

      # The text up to the parenthesis that closes the one just read, which is read past.
      def balanced
        start = @scanner.pos
        @scanner.string.byteslice(start, self.class.closing(@scanner) - start)
      end
    end
  end
end

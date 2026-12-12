# frozen_string_literal: true

require "strscan"

module Plastic
  module Hooks
    # A shell command line read as the shell reads it: words with their quotes removed, the operators between
    # commands, and redirections with their targets and here-document bodies. A quoted operator stays in its word, a
    # comment ends the line, and a here-document body is kept on its redirection rather than read as commands. A
    # command substitution, $(...) or `...`, stands in its word as $() and its text is kept, so the caller can read it
    # as a command of its own. So is one inside ${...}, inside $((...)) and in the body of a here-document whose
    # delimiter is not quoted, since the shell runs those too.
    class ShellLexer
      # A word with its quotes removed, and the texts of the command substitutions it holds.
      Word = Data.define(:text, :inner)
      # A redirection: its operator without the descriptor number, the word it names, the text a here-document or a
      # here-string gives the command, and the texts of the command substitutions its word and its body hold.
      Redirect = Data.define(:op, :target, :body, :inner)

      OPERATOR = /&&|\|\||;;|\|&|[;|&\n()]/
      REDIRECT = /\d*(<<<|<<-|<<|<>|<&|>&|>>|>\||&>>|&>|<|>)/
      SKIPPED = /(?:[ \t]|\\\n)+|#[^\n]*/
      STOP = /[ \t\n;&|()<>]/
      PIECES = {
        /'([^']*)'?/ => :captured, /\$'((?:\\.|[^'\\])*)'?/m => :ansi, /"/ => :quoted, /\$\(\(/ => :arithmetic,
        /\$\(|`/ => :substitution, /\$\{/ => :parameter, /\\(.)/m => :escaped,
        /[^ \t\n;&|()<>'"`\\$]+|[$\\]/ => :matched
      }.freeze
      QUOTED = {
        /\\(["\\$`\n])/ => :escaped, /\$\(\(/ => :arithmetic, /\$\(|`/ => :substitution, /\$\{/ => :parameter,
        /[^"\\$`]+|[\\$]/ => :matched
      }.freeze
      # The inside of ${...}: a quote, an escape, a nested expansion, or any other text up to the brace that ends it.
      PARAMETER = {
        /\\(.)/m => :escaped, /'([^']*)'?/ => :captured, /"/ => :quoted, /\$\(\(/ => :arithmetic,
        /\$\(|`/ => :substitution, /\$\{/ => :parameter, /[^}\\'"$`]+|\$/ => :matched
      }.freeze
      # A text the shell expands but does not split into words: the body of a here-document or the inside of $((...)).
      EXPANDED = {
        /\\([\\$`])/ => :escaped, /\$\(\(/ => :arithmetic, /\$\(|`/ => :substitution, /\$\{/ => :parameter,
        /[^\\$`]+|[\\$]/ => :matched
      }.freeze
      # A here-document delimiter with a quote or an escape in it, whose body the shell does not expand.
      LITERAL = /[^ \t\n;&|()<>]*['"\\]/
      PARTS = /'[^']*'?|"(?:\\.|[^"\\])*"?|\\.|[()]|[^'"\\()]+/m

      def self.tokens(line) = new(line).tokens

      # The texts of the command substitutions in a text the shell expands but does not split into words.
      def self.substitutions(text) = new(text).substitutions

      def initialize(line)
        @scanner = StringScanner.new(line.to_s)
        @tokens = []
        @pending = []
      end

      # The tokens of the line: a Word, a Redirect, or an operator as its text.
      def tokens
        token until @scanner.eos?
        bodies
        @tokens
      end

      # The texts of the command substitutions in the whole line, read as one expanded text.
      def substitutions = pieces(EXPANDED) { false }.inner

      private

      def token
        return if @scanner.skip(SKIPPED)
        return @tokens << Word.new(text: "$()", inner: [balanced]) if @scanner.skip(/[<>]\(/)
        return redirect(@scanner[1]) if @scanner.scan(REDIRECT)

        operator = @scanner.scan(OPERATOR)
        return @tokens << word unless operator

        @tokens << operator
        bodies if operator == "\n"
      end

      def redirect(op)
        @scanner.skip(/[ \t]*/)
        @pending << [@tokens.size, !@scanner.check(LITERAL)] if %w[<< <<-].include?(op)
        target = word unless @scanner.check(/[\n;&|()<>]|\z/)
        @tokens << Redirect.new(op:, target:, body: ("#{target&.text}\n" if op == "<<<"), inner: Array(target&.inner))
      end

      # The bodies of the here-documents the line opened, read from the lines after it.
      def bodies
        @pending.each { |index, expanded| @tokens[index] = here_document(@tokens[index], expanded) }
        @pending.clear
      end

      # A here-document with its body, and the command substitutions of the body when the shell expands it.
      def here_document(heredoc, expanded)
        text = body(heredoc)
        heredoc.with(body: text, inner: heredoc.inner + (expanded ? self.class.substitutions(text) : []))
      end

      def body(heredoc)
        tabs = (heredoc.op == "<<-") ? "\\t*" : ""
        text = @scanner.scan_until(/^#{tabs}#{Regexp.escape(heredoc.target&.text.to_s)}[ \t]*(?:\n|\z)/)
        return text.delete_suffix(@scanner.matched) if text

        @scanner.rest.tap { @scanner.terminate }
      end

      def word = pieces(PIECES) { @scanner.check(STOP) }

      # A Word of the pieces read up to the end of the text, or up to where the block says the word ends.
      def pieces(kinds)
        @text = +""
        @inner = []
        piece(kinds) until @scanner.eos? || yield
        Word.new(text: @text, inner: @inner)
      end

      def piece(kinds) = send(kinds.find { |pattern, _| @scanner.scan(pattern) }.last)

      def captured = @text << @scanner[1]

      # An escaped character as itself; an escaped newline joins two lines.
      def escaped = @text << @scanner[1].delete("\n")

      def ansi = @text << @scanner[1].gsub(/\\(.)/m, '\1')

      def matched = @text << @scanner.matched

      def quoted
        piece(QUOTED) until @scanner.eos? || @scanner.skip(/"/)
      end

      def arithmetic
        @inner.concat(self.class.substitutions(balanced.tap { @scanner.skip(/\)/) }))
        @text << "$()"
      end

      # A parameter expansion, ${...}, kept in the word as it is written, with the command substitutions inside it.
      def parameter
        @text << "${"
        piece(PARAMETER) until @scanner.eos? || @scanner.skip(/\}/)
        @text << "}"
      end

      def substitution
        @inner << ((@scanner.matched == "`") ? backquoted : balanced)
        @text << "$()"
      end

      def backquoted
        text = @scanner.scan(/(?:\\.|[^`\\])*/m)
        @scanner.skip(/`/)
        text.gsub(/\\([`\\$])/, '\1')
      end

      # The text up to the parenthesis that closes the one just read, with quoted parentheses left in it.
      def balanced
        depth = 1
        text = +""
        while (part = @scanner.scan(PARTS))
          depth += { "(" => 1, ")" => -1 }.fetch(part, 0)
          break if depth.zero?

          text << part
        end
        text
      end
    end
  end
end

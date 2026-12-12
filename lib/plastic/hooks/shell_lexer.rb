# frozen_string_literal: true

require "strscan"

module Plastic
  module Hooks
    # A shell command line read as the shell reads it: words with their quotes removed, the operators between
    # commands, and redirections with their targets and here-document bodies. A quoted operator stays in its word, a
    # comment ends the line, and a here-document body is kept on its redirection rather than read as commands. A
    # command substitution, $(...) or `...`, stands in its word as $() and its text is kept, so the caller can read it
    # as a command of its own.
    class ShellLexer
      # A word with its quotes removed, and the texts of the command substitutions it holds.
      Word = Data.define(:text, :inner)
      # A redirection: its operator without the descriptor number, the word it names, and the text a here-document or
      # a here-string gives the command.
      Redirect = Data.define(:op, :target, :body)

      OPERATOR = /&&|\|\||;;|\|&|[;|&\n()]/
      REDIRECT = /\d*(<<<|<<-|<<|<>|<&|>&|>>|>\||&>>|&>|<|>)/
      SKIPPED = /(?:[ \t]|\\\n)+|#[^\n]*/
      STOP = /[ \t\n;&|()<>]/
      PIECES = {
        /'([^']*)'?/ => :captured, /\$'((?:\\.|[^'\\])*)'?/m => :ansi, /"/ => :quoted, /\$\(\(/ => :arithmetic,
        /\$\(|`/ => :substitution, /\$\{[^}]*\}?/ => :matched, /\\(.)/m => :escaped,
        /[^ \t\n;&|()<>'"`\\$]+|[$\\]/ => :matched
      }.freeze
      QUOTED = {
        /\\(["\\$`\n])/ => :escaped, /\$\(\(/ => :arithmetic, /\$\(|`/ => :substitution, /\$\{[^}]*\}?/ => :matched,
        /[^"\\$`]+|[\\$]/ => :matched
      }.freeze
      PARTS = /'[^']*'?|"(?:\\.|[^"\\])*"?|\\.|[()]|[^'"\\()]+/m

      def self.tokens(line) = new(line).tokens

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
        target = word unless @scanner.check(/[\n;&|()<>]|\z/)
        @pending << @tokens.size if %w[<< <<-].include?(op)
        @tokens << Redirect.new(op:, target:, body: ("#{target&.text}\n" if op == "<<<"))
      end

      # The bodies of the here-documents the line opened, read from the lines after it.
      def bodies
        @pending.each { |index| @tokens[index] = @tokens[index].then { |heredoc| heredoc.with(body: body(heredoc)) } }
        @pending.clear
      end

      def body(heredoc)
        tabs = (heredoc.op == "<<-") ? "\\t*" : ""
        text = @scanner.scan_until(/^#{tabs}#{Regexp.escape(heredoc.target&.text.to_s)}[ \t]*(?:\n|\z)/)
        return text.delete_suffix(@scanner.matched) if text

        @scanner.rest.tap { @scanner.terminate }
      end

      def word
        @text = +""
        @inner = []
        piece(PIECES) until @scanner.eos? || @scanner.check(STOP)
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
        balanced
        @scanner.skip(/\)/)
        @text << "$()"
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

# frozen_string_literal: true

require "strscan"
require_relative "shell_pieces"

module Plastic
  module Hooks
    # A shell command line read as the shell reads it: words with their quotes removed, the operators between
    # commands, and redirections with their targets and here-document bodies. A quoted operator stays in its word, a
    # comment ends the line, and a here-document body is kept on its redirection rather than read as commands. A
    # command substitution, $(...) or `...`, stands in its word as $() and its text is kept, so the caller can read it
    # as a command of its own. So is one inside ${...}, inside $((...)) and in the body of a here-document whose
    # delimiter is not quoted, since the shell runs those too. ShellPieces reads the pieces of each word.
    class ShellLexer
      include ShellPieces

      # A redirection: its operator without the descriptor number, the word it names, the text a here-document or a
      # here-string gives the command, the texts of the command substitutions its word and its body hold, and the
      # texts of those whose output stands in the body as $(), in order.
      Redirect = Data.define(:op, :target, :body, :inner, :substituted)

      OPERATOR = /&&|\|\||;;|\|&|[;|&\n()]/
      REDIRECT = /\d*(<<<|<<-|<<|<>|<&|>&|>>|>\||&>>|&>|<|>)/
      SKIPPED = /(?:[ \t]|\\\n)+|#[^\n]*/
      STOP = /[ \t\n;&|()<>]/
      # A here-document delimiter with a quote or an escape in it, whose body the shell does not expand.
      LITERAL = /[^ \t\n;&|()<>]*['"\\]/
      # Where the delimiter line of a here-document ends: at the end of its line, and inside $(...) also before the
      # parenthesis that closes it, as bash reads it.
      LINE_END = /\n|\z/
      NESTED_END = /\n|\z|(?=\))/
      DEPTH = { "(" => 1, ")" => -1 }.freeze
      # What stands for a process substitution, <(...) or >(...), which is a word of its own or the target of a
      # redirection, and how one starts.
      PROCESS = "$<(#{MARK})".freeze
      PROCESS_START = /[<>]\(/

      def self.tokens(line) = new(line).tokens

      # Whether a word of the text holds a quote or a backquote that is never closed.
      def self.unclosed?(text)
        tokens(text).flat_map { |token| token.is_a?(Redirect) ? [token.target] : [token] }.grep(Word).any? { |word| word.text.include?(UNCLOSED) }
      end

      # A text the shell expands but does not split into words, such as the body of a here-document, as one Word.
      def self.expanded(text) = new(text).expanded

      # The texts of the command substitutions in a text the shell expands but does not split into words.
      def self.substitutions(text) = expanded(text).inner

      # Reads `scanner` as commands up to the parenthesis that closes an open one, and gives where that parenthesis
      # starts, or the end of the text when none closes it.
      def self.closing(scanner) = new(nil, scanner, ends: NESTED_END).closing

      def initialize(line, scanner = StringScanner.new(line.to_s), ends: LINE_END)
        @scanner = scanner
        @ends = ends
        @tokens = []
        @pending = []
      end

      # The tokens of the line: a Word, a Redirect, or an operator as its text.
      def tokens
        token until @scanner.eos?
        bodies
        @tokens
      end

      def expanded = pieces(EXPANDED) { false }

      def closing
        depth = 1
        until @scanner.eos?
          count = @tokens.size
          token
          depth += DEPTH.fetch(@tokens.last, 0) if @tokens.size > count
          return @scanner.pos - 1 if depth.zero?
        end
        @scanner.pos
      end

      private

      def token
        return if @scanner.skip(SKIPPED)
        return @tokens << process if @scanner.skip(PROCESS_START)
        return redirect(@scanner[1]) if @scanner.scan(REDIRECT)

        operator = @scanner.scan(OPERATOR)
        return @tokens << word unless operator

        @tokens << operator
        bodies if operator == "\n"
      end

      def redirect(op)
        @scanner.skip(/[ \t]*/)
        @pending << [@tokens.size, !@scanner.check(LITERAL)] if %w[<< <<-].include?(op)
        target = @scanner.skip(PROCESS_START) ? process : (word unless @scanner.check(/[\n;&|()<>]|\z/))
        @tokens << ((op == "<<<") ? here_string(target) : Redirect.new(op:, target:, body: nil, inner: Array(target&.inner), substituted: []))
      end

      # A here-string, whose body is its word with a newline after it.
      def here_string(target)
        inner = Array(target&.inner)
        Redirect.new(op: "<<<", target:, body: "#{target&.text}\n", inner:, substituted: Array(target&.substituted))
      end

      # The bodies of the here-documents the line opened, read from the lines after it.
      def bodies
        @pending.each { |index, expanded| @tokens[index] = here_document(@tokens[index], expanded) }
        @pending.clear
      end

      # A here-document with its body, expanded with its command substitutions when the shell expands it.
      def here_document(heredoc, expanded)
        text = body(heredoc)
        return heredoc.with(body: text) unless expanded

        word = self.class.expanded(text)
        heredoc.with(body: word.text, inner: heredoc.inner + word.inner, substituted: word.substituted)
      end

      def body(heredoc)
        tabs = (heredoc.op == "<<-") ? "\\t*" : ""
        text = @scanner.scan_until(/^#{tabs}#{Regexp.escape(heredoc.target&.text.to_s)}[ \t]*(?:#{@ends})/)
        return text.delete_suffix(@scanner.matched) if text

        @scanner.rest.tap { @scanner.terminate }
      end

      def word = pieces(PIECES, splitting: true) { @scanner.check(STOP) }

      def process = Word.new(text: PROCESS, inner: [balanced], substituted: [], split: false)
    end
  end
end

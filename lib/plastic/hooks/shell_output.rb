# frozen_string_literal: true

require_relative "shell_command"
require_relative "shell_lexer"

module Plastic
  module Hooks
    # The text a command substitution prints, as far as its words show it, so that a word or a script made from that
    # text can be read. Its words show it when each of its commands is echo, printf, or cat with a here-document or a
    # here-string and no file, or no command at all, joined by a newline, ; or &&, with no output redirection. The
    # output of any other substitution stays $() in the text, and the guard does not read a script that holds it.
    module ShellOutput
      JOINS = ["\n", ";", "&&"].freeze
      ECHO_FLAGS = /\A-[neE]+\z/
      HERE = %w[<< <<- <<<].freeze

      # A text with the output of each command substitution put in for the $() that stands for it, in order, where
      # the words of the substitution show what it prints.
      def self.value(text, substituted)
        return text if substituted.empty?

        outputs = substituted.map { |inner| printed(inner) || ShellLexer::SUBSTITUTED }
        text.gsub(ShellLexer::SUBSTITUTED) { outputs.shift || ShellLexer::SUBSTITUTED }
      end

      # The text that `text`, run as a command substitution, prints, with its last newlines removed; nil when one of
      # its commands prints what its words do not show.
      def self.printed(text)
        chunks = ShellLexer.tokens(text).slice_when { |one, other| [one, other].any?(String) }
        outputs = chunks.map { |chunk| chunk.first.is_a?(String) ? joined(chunk.first) : output(chunk) }
        outputs.join.sub(/\n+\z/, "") unless outputs.include?(nil)
      end

      # The empty text an operator between two commands adds, or nil when it is not one that runs each in turn.
      def self.joined(operator) = ("" if JOINS.include?(operator))

      # What one simple command prints, or nil when its words do not show it.
      def self.output(tokens)
        words, redirects = tokens.partition { |token| token.is_a?(ShellLexer::Word) }
        command = ShellCommand.new(words.map { |word| value(word.text, word.substituted) }, redirects.map { |redirect| filled(redirect) })
        command.written.empty? ? shown(command) : nil
      end

      # A redirection with the text of its word as its target and the output of each substitution put in its body.
      def self.filled(redirect)
        body = redirect.body
        redirect.with(target: redirect.target&.text, body: body && value(body, redirect.substituted))
      end

      def self.shown(command)
        words = command.words.drop(1)
        case command.verb
        when "" then read_file?(command) ? nil : ""
        when "echo" then echoed(words)
        when "printf" then printf(words)
        when "cat" then here(command, words)
        end
      end

      # Whether a command of no words reads a file, as $(< file) does to print that file.
      def self.read_file?(command) = command.redirects.any? { |redirect| redirect.op == "<" }

      # What echo prints: its words, and a newline unless -n is given.
      def self.echoed(words)
        flags = words.take_while { |word| word.match?(ECHO_FLAGS) }
        text = words.drop(flags.size).join(" ")
        ShellCommand.marked((flags.any? { |flag| flag.include?("n") }) ? text : "#{text}\n")
      end

      def self.printf(words)
        words = words.drop(1) if words.first == "--"
        ShellCommand.printed(*words) unless words.first.to_s.start_with?("-")
      end

      # What cat prints from a here-document or a here-string, when it reads no file.
      def self.here(command, words)
        body = command.redirects.find { |redirect| HERE.include?(redirect.op) }&.body
        body if (words - ["-"]).empty?
      end

      private_class_method :joined, :output, :filled, :shown, :read_file?, :echoed, :printf, :here
    end
  end
end

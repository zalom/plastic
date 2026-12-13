# frozen_string_literal: true

module Plastic
  module Hooks
    # The words after a shell such as sh or bash, read as the shell reads them: its options up to --, - or the first
    # word that is not an option, and the operands after them. With -c the first operand is the script and the rest
    # are $0 and on. With -s, or with no operand, the script comes on standard input and the operands are $1 and on.
    # Otherwise the first operand is a program file, which is $0, and standard input is its script only when it is
    # /dev/stdin or another device path of it.
    class ShellOptions
      # An option whose value is the next word: -o and -O with any flags before them, and the long options that name a
      # file or a mode.
      VALUED = /\A[-+][a-zA-Z]*[oO]\z/
      LONG_VALUED = %w[--rcfile --init-file --emulate].freeze
      # The long option of fish whose value is the script, as -c is.
      COMMAND = /\A--command(?:=(.*))?\z/m
      FLAGS = /\A-[a-zA-Z]+\z/
      ENDS = %w[-- -].freeze
      # The files that are standard input: /dev/stdin, and a descriptor as /dev/fd/N or /proc/self/fd/N names it.
      STANDARD_INPUT = %r{\A(?:/dev/stdin|/dev/fd/\d+|/proc/self/fd/\d+)\z}

      def self.stdin_file?(word) = STANDARD_INPUT.match?(word.to_s)

      def initialize(words)
        @operands = words.dup
        @flags = +""
        @given = []
        read_options
      end

      # The script given as a word, as with -c, or nil.
      def script = command? ? (@given + @operands).first : nil

      # Whether the shell reads its script on standard input.
      def stdin? = !command? && (reads_stdin? || self.class.stdin_file?(@operands.first))

      # The program file the shell runs, or nil when its script is a word or comes on standard input.
      def file = (@operands.first unless command? || stdin?)

      # The words the script gets as $0 and on; `name` is the shell as the command names it, which is $0 when the
      # script comes on standard input.
      def parameters(name)
        return (@given + @operands).drop(1) if command?

        reads_stdin? ? [name, *@operands] : @operands
      end

      private

      def command? = @flags.include?("c") || @given.any?

      def reads_stdin? = @flags.include?("s") || @operands.empty?

      def read_options
        while option?(@operands.first)
          word = @operands.shift
          break if ENDS.include?(word)

          option(word)
        end
      end

      def option?(word) = word.to_s.match?(/\A[-+]./m) || word == "-"

      def option(word)
        return @operands.shift if word.match?(VALUED) || LONG_VALUED.include?(word)
        return command(word[COMMAND, 1]) if word.match?(COMMAND)

        @flags << word if word.match?(FLAGS)
      end

      # The script --command gives: its value after =, or else the first operand, as with -c.
      def command(value)
        value ? @given << value : @flags << "c"
      end
    end
  end
end

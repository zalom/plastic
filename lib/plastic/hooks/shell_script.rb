# frozen_string_literal: true

require_relative "script_writes"

module Plastic
  module Hooks
    # The scripts an interpreter command runs, and what they may write. A script comes after an inline flag such as
    # -e, -c or --eval; with none, and no program file named, it comes on standard input: a here-document, a
    # here-string or the text of the command before it on a pipe. A program file is not read. A script given to a
    # shell is read as shell commands by the caller; any other script writes only when its text shows a write call.
    class ShellScript
      LANGUAGES = {
        shell: %w[sh bash zsh dash ksh fish], awk: %w[awk gawk mawk nawk],
        program: %w[ruby python perl node bun deno osascript]
      }.flat_map { |language, verbs| verbs.product([language]) }.to_h.freeze
      HERE = %w[<< <<- <<<].freeze

      def initialize(command, stdin)
        @command = command
        @stdin = stdin
        @language = LANGUAGES[command.verb.sub(/[\d.]+\z/, "")]
      end

      def shell? = @language == :shell

      # The texts the command runs as its scripts.
      def texts
        return [] unless @language
        return [awk_program].compact if @language == :awk

        inline = @command.scripts_after_flags
        return inline unless inline.empty?

        [nil, "-"].include?(operands.first) ? [stdin].compact : []
      end

      # The words a script that writes may write: the paths in its text, and the arguments of a program it is given.
      def written
        writing = texts.select { |text| ScriptWrites.writes?(text, @language) }
        writing.empty? ? [] : [*writing.flat_map { |text| ScriptWrites.words(text) }, *arguments]
      end

      private

      def arguments = (@language == :program) ? operands - texts - ["-"] : []

      def operands = @command.words.drop(1).reject { |word| word.empty? || (word.start_with?("-") && word != "-") }

      def stdin
        ops = @command.redirects.map(&:op)
        given = ops.index { |op| HERE.include?(op) }
        return @command.redirects[given].body if given

        @stdin unless ops.include?("<")
      end

      # The program of an awk command: its first argument after the options and their values, or nil when it reads
      # its program from a file with -f.
      def awk_program
        words = @command.words.drop(1)
        while (word = words.shift)
          return if word.start_with?("-f")
          next words.shift if %w[-F -v].include?(word)
          return word unless word.start_with?("-")
        end
      end
    end
  end
end

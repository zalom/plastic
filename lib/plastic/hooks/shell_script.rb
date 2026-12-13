# frozen_string_literal: true

require_relative "script_writes"
require_relative "shell_lexer"
require_relative "shell_options"

module Plastic
  module Hooks
    # The scripts an interpreter command runs, and what they may write. A script comes after an inline flag such as
    # -e, -c or --eval; with none, and no program file named, it comes on standard input: a here-document, a
    # here-string or the text of the command before it on a pipe. A shell reads its options as ShellOptions says. A
    # program file is not read. A script given to a shell, and the words of eval, are read as shell commands by the
    # caller; any other script writes only when its text shows a write call. A script that holds the output of a
    # command substitution its words do not show, a shell script with a quote it never closes, or a program file that is a process substitution,
    # is unread.
    class ShellScript
      LANGUAGES = {
        shell: %w[sh bash zsh dash ksh mksh yash posh ash fish csh tcsh], current: %w[eval source . alias], awk: %w[awk gawk mawk nawk],
        program: %w[ruby python perl node bun deno osascript]
      }.flat_map { |language, verbs| verbs.product([language]) }.to_h.freeze
      HERE = %w[<< <<- <<<].freeze
      # The languages that read a script on standard input when they are given none, and what stands in a script for
      # the output of a command substitution and for a process substitution.
      READS_INPUT = %i[shell current program].freeze
      SUBSTITUTED = ShellLexer::SUBSTITUTED
      PROCESS = ShellLexer::PROCESS

      def initialize(command, stdin)
        @command = command
        @stdin = stdin
        verb = command.verb
        @language = LANGUAGES[verb] || LANGUAGES[verb.sub(/[\d.]+\z/, "")]
      end

      # Whether the script is read as shell commands: a script given to a shell, or one the shell itself runs.
      def shell? = %i[shell current].include?(@language)

      # Whether the shell itself runs the script, as for eval and source, so that its cd and its variables stay.
      def current? = @language == :current

      # The positional parameters of a script given to a shell: $0 and on, and $@ and $* for all of them but $0.
      def positional
        zero, *rest = options.parameters(@command.words.first)
        return {} unless zero

        rest.each.with_index(1).to_h { |word, index| [index.to_s, [word]] }.merge("0" => [zero], "@" => rest, "*" => rest)
      end

      # The texts the command runs as its scripts.
      def texts
        return [] unless @language
        return [awk_program].compact if @language == :awk
        return words_text if %w[eval alias].include?(@command.verb)
        return shell_texts if @language == :shell

        inline = @command.scripts_after_flags
        return inline unless inline.empty?

        standard_input?(operands.first) ? [stdin].compact : []
      end

      # The texts of its scripts that hold the output of a substitution the guard cannot read: a script with $() in
      # it, one piped from a command given a process substitution, and a program file or a standard input that a
      # process substitution gives.
      def unread
        piped = stdin
        found = texts.select { |text| text.include?(SUBSTITUTED) || (text == piped && text.include?(PROCESS)) || unclosed?(text) }
        [*found, *[program, input].select { |word| word == PROCESS }]
      end

      def unread? = unread.any?

      # The words a script that writes may write: the paths in its text, the values of the variables in `values` that
      # it names, and the arguments of a program it is given.
      def written(values = {})
        writing = texts.select { |text| ScriptWrites.writes?(text, @language) }
        found = writing.flat_map { |text| [*ScriptWrites.words(text), *ScriptWrites.variables(text, values)] }
        writing.empty? ? [] : [*found, *arguments]
      end

      private

      # The words of eval joined, or the value of each alias, as the script of the command.
      def words_text = (@command.verb == "eval") ? [@command.words.drop(1).join(" ")] : aliased

      # The value of each alias the command defines, read as a shell script as the words of eval are.
      def aliased = @command.words.drop(1).filter_map { |word| word[/\A[^=]+=(.*)\z/m, 1] }

      def standard_input?(word) = word.nil? || word == "-" || ShellOptions.stdin_file?(word)

      # Whether a script given to a shell holds a quote it never closes, which hides the commands after it.
      def unclosed?(text) = shell? && ShellLexer.unclosed?(text)

      def options = ShellOptions.new(@command.words.drop(1))

      def shell_texts
        shell = options
        script = shell.script
        return [script] if script

        shell.stdin? ? [stdin].compact : []
      end

      # The program file the command runs instead of a script it is given, or nil.
      def program
        return options.file if @language == :shell
        operands.first if %i[current program].include?(@language) && texts.empty?
      end

      # The word a < redirection names when the command reads its script there, or nil.
      def input
        return unless READS_INPUT.include?(@language) && texts.empty? && program.nil?

        @command.redirects.find { |redirect| redirect.op == "<" }&.target
      end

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

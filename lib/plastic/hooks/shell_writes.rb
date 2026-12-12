# frozen_string_literal: true

require_relative "shell_command"
require_relative "shell_folder"
require_relative "shell_lexer"
require_relative "shell_script"

module Plastic
  module Hooks
    # The paths a shell command line writes, as far as its words show. The line is read as the shell reads it, one
    # simple command at a time: the target of an output redirection, the files a command such as rm, mv, cp, tee, an
    # editor, dd or sed -i changes, and what a script that shows a write call names. A command substitution and a
    # script given to a shell, with the words after it as its arguments, are read as commands of their own; the words
    # of eval and what source reads are read as commands of the shell itself. A variable the line assigns is expanded;
    # a word that holds any other variable, except the home folders, is left out, as is a relative path after a cd to
    # a folder the words do not show. A read, such as cat, grep or sqlite3, names no path, and a program file is not
    # read.
    class ShellWrites
      PIPES = %w[| |&].freeze
      VARIABLE = /\$(?:\{(\w+|[@*])\}|(\w+|[@*]))/
      HOMES = %r{\A(?:~|\$\{?(?:PLASTIC_)?HOME\}?)(?=/|\z)}

      def self.paths(line) = new.read(line).paths

      def initialize
        @folder = ShellFolder.new
        @values = {}
        @found = []
      end

      def paths = @found.uniq

      # Reads one shell text, command by command, and returns itself.
      def read(text)
        chunks = ShellLexer.tokens(text).slice_when { |one, other| [one, other].any?(String) }
        chunks.reduce(nil) { |pipe, (head, *rest)| head.is_a?(String) ? operator(head, pipe) : simple_command([head, *rest], pipe) }
        self
      end

      private

      # Follows a subshell and passes the output of the command before a pipe on to the next one.
      def operator(token, output)
        @folder.enter if token == "("
        @folder.leave if token == ")"
        output if PIPES.include?(token)
      end

      def simple_command(tokens, stdin)
        words, redirects = tokens.partition { |token| token.is_a?(ShellLexer::Word) }
        [*words, *redirects].flat_map(&:inner).each { |text| subshell(text) }
        command = expanded_command(words, redirects)
        follow(command, ShellScript.new(command, stdin))
        command.output
      end

      def expanded_command(words, redirects)
        ShellCommand.new(words.flat_map { |word| expand(word.text) }, redirects.flat_map { |redirect| expanded(redirect) })
      end

      def follow(command, script)
        @values.merge!(command.assignments)
        record(command.written)
        script.shell? ? read_scripts(script) : record(script.written(@values.merge(command.environment)))
        @folder.change(known(command.folder)) if command.cd?
      end

      # Reads the scripts given to a shell: in the shell itself for eval and source, else each in a subshell with its
      # positional parameters.
      def read_scripts(script)
        script.texts.each { |text| script.current? ? read(text) : subshell(text, script.positional) }
      end

      # Reads a text in a subshell, which keeps its cd and its variables to itself.
      def subshell(text, positional = {})
        outside = @values
        @values = @values.merge(positional)
        @folder.enter
        read(text)
        @folder.leave
        @values = outside
      end

      def record(words) = @found.concat(words.filter_map { |word| known(word) && @folder.resolve(word) })

      # The word when it names a path the line shows: no variable left in it other than a home folder at its start.
      def known(word)
        word if word && !word.empty? && !word.sub(HOMES, "").include?("$")
      end

      def expanded(redirect)
        target = redirect.target
        target ? expand(target.text).map { |text| redirect.with(target: text) } : [redirect]
      end

      # The texts of a word with each variable the line assigned put in, one text for each value of a loop variable.
      def expand(text)
        names = text.scan(VARIABLE).flatten.compact.uniq.select { |name| @values.key?(name) }
        names.reduce([text]) do |texts, name|
          quoted = Regexp.escape(name)
          pattern = /\$(?:\{#{quoted}\}|#{quoted}(?!\w))/
          texts.flat_map { |each| @values[name].map { |value| each.gsub(pattern) { value } } }
        end
      end
    end
  end
end

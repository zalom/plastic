# frozen_string_literal: true

require_relative "shell_command"
require_relative "shell_folder"
require_relative "shell_lexer"
require_relative "shell_output"
require_relative "shell_script"

module Plastic
  module Hooks
    # The paths a shell command line writes, as far as its words show. The line is read as the shell reads it, one
    # simple command at a time: the target of an output redirection, the files a command such as rm, mv, cp, tee, an
    # editor, dd or sed -i changes, and what a script that shows a write call names. A command substitution and a script
    # given to a shell, with its positional parameters, are read as commands of their own; the words of eval and what
    # source reads are read as commands of the shell itself. A variable the line assigns, the default value of one it
    # does not assign, and the output of a substitution whose words show it, are put in, and a word outside quotes is
    # split where they put a space; a word that holds any other variable, except the home folders, is left out, as is a
    # relative path after a cd to a folder the words do not show. A read, such as cat, grep or sqlite3, names no path,
    # and a program file is not read. A script that holds the output of a substitution the words do not show is unread,
    # and is kept in unread.
    class ShellWrites
      PIPES = %w[| |&].freeze
      VARIABLE = /\$(?:\{(\w+|[@*])\}|(\w+|[@*]))/
      HOMES = ShellCommand::HOMES
      # A ${NAME:-WORD}, ${NAME-WORD}, ${NAME:=WORD} or ${NAME=WORD} expansion, which gives WORD when NAME is not set.
      DEFAULT = /\$\{(\w+):?[-=]([^{}]*)\}/

      def self.paths(line) = new.read(line).paths

      def initialize
        @folder = ShellFolder.new
        @values = {}
        @found = []
        @unread = []
      end

      def paths = @found.uniq

      # The scripts of the line that hold the output of a substitution the words do not show.
      def unread = @unread.uniq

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
        command.runs.each { |started| read_started(started) }
        command.output
      end

      # Reads a command that another command runs from its own words, such as the -exec of find, in a subshell.
      def read_started(words)
        command = ShellCommand.new(words)
        isolated { follow(command, ShellScript.new(command, nil)) }
      end

      def expanded_command(words, redirects)
        ShellCommand.new(words.zip(assigned(words)).flat_map { |word, assignment| words_of(word, assignment) },
          redirects.flat_map { |redirect| expanded(redirect) })
      end

      # Whether each word is an assignment, NAME=VALUE, before the command or after export, local, declare, readonly or
      # typeset, which the shell never splits into words.
      def assigned(words)
        verb = nil
        words.map do |word|
          assignment = word.text.match?(ShellCommand::ASSIGNMENT) && (verb.nil? || ShellCommand::DECLARE.include?(verb))
          verb ||= word.text unless word.text.match?(ShellCommand::ASSIGNMENT) || ShellCommand::RESERVED.include?(word.text)
          assignment
        end
      end

      # The words a word gives: the output of its substitutions and the values of its variables put in, split where
      # they put a space when it stands outside quotes, unless it is an assignment.
      def words_of(word, assignment = false)
        texts = expand(ShellOutput.value(word.text, word.substituted))
        (word.split && !assignment) ? texts.flat_map(&:split) : texts
      end

      def follow(command, script)
        @values.merge!(command.assignments)
        record(command.written)
        @unread.concat(script.unread)
        script.shell? ? read_scripts(script) : record(script.written(@values.merge(command.environment)))
        @folder.change(known(command.folder)) if command.cd?
      end

      # Reads the scripts given to a shell: in the shell itself for eval and source, else each in a subshell with its
      # positional parameters.
      def read_scripts(script)
        script.texts.each { |text| script.current? ? read(text) : subshell(text, script.positional) }
      end

      # Reads a text in a subshell, which keeps its cd and its variables to itself.
      def subshell(text, positional = {}) = isolated(positional) { read(text) }

      def isolated(positional = {})
        outside = @values
        @values = @values.merge(positional)
        @folder.enter
        yield
        @folder.leave
        @values = outside
      end

      def record(words) = @found.concat(words.filter_map { |word| known(word) && @folder.resolve(word) })

      # The word when it names a path the line shows: no variable left in it other than a home folder at its start.
      def known(word)
        word if word && !word.empty? && !word.sub(HOMES, "").include?("$")
      end

      # A redirection with the output of its substitutions put in its body, once for each text its word gives.
      def expanded(redirect)
        body = redirect.body
        filled = redirect.with(body: body && ShellOutput.value(body, redirect.substituted))
        target = redirect.target
        target ? expand(ShellOutput.value(target.text, target.substituted)).map { |text| filled.with(target: text) } : [filled]
      end

      # The texts of a word with each variable the line assigned put in, one text for each value of a loop variable.
      def expand(text)
        text = defaulted(text)
        names = text.scan(VARIABLE).flatten.compact.uniq.select { |name| @values.key?(name) }
        names.reduce([text]) do |texts, name|
          quoted = Regexp.escape(name)
          pattern = /\$(?:\{#{quoted}\}|#{quoted}(?!\w))/
          texts.flat_map { |each| @values[name].map { |value| each.gsub(pattern) { value } } }
        end
      end

      # A text with each expansion that has a default value read as that value when the line does not assign its
      # variable, as the shell reads it when the variable is not set.
      def defaulted(text)
        text.gsub(DEFAULT) do
          name, word = Regexp.last_match.captures
          @values.key?(name) ? "${#{name}}" : word
        end
      end
    end
  end
end

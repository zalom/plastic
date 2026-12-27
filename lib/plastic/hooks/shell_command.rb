# frozen_string_literal: true

require_relative "shell_lexer"

module Plastic
  module Hooks
    # One simple command of a shell line, from its words and its redirections: the paths it writes, the folder a cd
    # moves to, the variables it assigns, the text it passes down a pipe, and the commands it runs from its own words.
    # Its words are read after any leading reserved word such as if or do, any assignment, and any wrapper such as
    # sudo, timeout or xargs with its options. A verb that holds a variable or a substitution the words do not show
    # may be any command, so each argument of it counts as written.
    class ShellCommand
      RESERVED = %w[! { } if then else elif do while until].freeze
      # The commands that run the command after them, each with the options whose value is the next word, and the
      # number of operands before that command, such as the duration of timeout.
      NONE = /(?!)/
      WRAPPERS = {
        "sudo" => [/\A-[ugCDhprtTU]\z/, 0], "doas" => [/\A-[uC]\z/, 0], "env" => [/\A-[uCSP]\z/, 0], "command" => [NONE, 0],
        "nohup" => [NONE, 0], "busybox" => [NONE, 0], "exec" => [/\A-a\z/, 0], "builtin" => [NONE, 0], "time" => [NONE, 0],
        "nice" => [/\A-n\z/, 0], "ionice" => [/\A-[cnp]\z/, 0], "stdbuf" => [/\A-[ioe]\z/, 0], "timeout" => [/\A-[sk]\z/, 1],
        "xargs" => [/\A-[IdEaLnPs]\z/, 0]
      }.freeze
      # The options of ssh whose value is the next word, and the words after which find runs a command.
      SSH_VALUED = /\A-[BbcDEeFIiJLlmOoPpQRSWw]\z/
      FIND_RUNS = %w[-exec -execdir -ok -okdir].freeze
      FIND_ENDS = %w[; +].freeze
      DECLARE = %w[export local declare readonly typeset].freeze
      ASSIGNMENT = /\A([A-Za-z_]\w*)=(.*)\z/m
      OUTPUT = %w[> >> >| &> &>> <>].freeze
      KINDS = {
        all: %w[rm rmdir mv touch mkdir truncate unlink ln tee vi vim nvim nano emacs ed ex pico micro],
        last: %w[cp install rsync], mode: %w[chmod chown chgrp], dd: %w[dd], in_place: %w[sed perl ruby]
      }.flat_map { |kind, verbs| verbs.product([kind]) }.to_h.freeze
      IN_PLACE = { "sed" => /\A(?:-[a-zA-Z]*i|--in-place)/, "perl" => /\A-(?![rIMmCEKTxFW0])[a-zA-Z]*i/ }
        .then { |flags| flags.merge("ruby" => flags["perl"]) }.freeze
      # The flag whose next word is a script, alone or at the end of a cluster of flags: -e or -f for sed, -e for ruby
      # and osascript, -e or -E for perl, -c for python, -e, -p, --eval or --print for node and bun, and -e, -c, -E or
      # --eval for any other command. A cluster that starts with a flag whose value is attached, such as -rtime, gives
      # no script.
      SCRIPT_FLAG = {
        "sed" => /\A(?:-[a-zA-Z]*[ef]|--expression|--file)\z/, "ruby" => /\A-(?![rIECxFKTW])[a-zA-Z0-9]*e\z/,
        "perl" => /\A-(?![rIMmCxFW])[a-zA-Z0-9]*[eE]\z/, "python" => /\A-[a-zA-Z]*c\z/, "osascript" => /\A-e\z/,
        "node" => /\A(?:--eval|--print|-[a-zA-Z]*[ep])\z/, "bun" => /\A(?:--eval|--print|-[a-zA-Z]*[ep])\z/
      }.tap { |flags| flags.default = /\A(?:--eval|-[a-zA-Z]*[ecE])\z/ }.freeze
      # A conversion of a printf format, such as %s or %-5d.
      FORMAT = /%[-+ #0-9.]*[a-zA-Z]/
      # A home folder at the start of a word, which the guard reads as the folder it names.
      HOMES = %r{\A(?:~|\$\{?(?:PLASTIC_)?HOME\}?)(?=/|\z)}

      attr_reader :words, :redirects, :verb

      # A text of echo or printf that holds a backslash, with the mark of text the guard cannot read put after it: a
      # shell or zsh decodes the escapes of echo and printf, and the guard does not.
      def self.marked(text) = text.include?("\\") ? "#{text}#{ShellLexer::SUBSTITUTED}" : text

      # The text printf prints: its format filled from its values, once for each round of them, with \n as a newline.
      def self.printed(format = "", *values)
        rounds = values.empty? ? [[]] : values.each_slice([format.scan(FORMAT).size, 1].max)
        marked(rounds.map { |round| format.gsub(FORMAT) { round.shift.to_s } }.join.gsub("\\n", "\n"))
      end

      # The variables a list of words assigns, each to its list of values.
      def self.values_of(words)
        pairs = words.filter_map { |word| word.match(ASSIGNMENT)&.captures }
        pairs.group_by(&:first).transform_values { |found| found.map(&:last) }
      end

      def initialize(words, redirects = [])
        @words = command_words(words)
        @leading = words.take(words.size - @words.size)
        @redirects = redirects
        @verb = File.basename(@words.first.to_s)
      end

      # The words this command writes to: the target of each output redirection and the files its verb changes.
      def written = [*redirected, *(unknown? ? arguments : changed)]

      # The variables a command of assignments alone, an export or a for loop sets, each to its list of values.
      def assignments
        return { @words[1] => @words.drop(3) } if loop?

        self.class.values_of(assigning)
      end

      # The variables the assignments before the command set for that command alone, as F in F=a ruby -e ...
      def environment = self.class.values_of(@leading)

      def cd? = %w[cd pushd popd].include?(@verb)

      # The folder a cd moves to: its argument, or the home folder when it has none; nil when the words do not show
      # it, as for cd - and popd.
      def folder
        target = @words.drop(1).find { |word| word == "-" || !word.start_with?("-") }
        return "~" if target.nil? && @verb == "cd"

        target unless target == "-" || @verb == "popd"
      end

      # The text this command passes down a pipe: its here-document body, the text printf prints, or else its
      # arguments.
      def output = @redirects.filter_map(&:body).first || ((@verb == "printf") ? self.class.printed(*arguments) : self.class.marked(arguments.join(" ")))

      # The words after each flag that gives a script, such as the -e of ruby or of sed.
      def scripts_after_flags
        flag = SCRIPT_FLAG[@verb.sub(/[\d.]+\z/, "")]
        @words.each_cons(2).filter_map { |given, value| value if given.match?(flag) }
      end

      def arguments = @words.drop(1).reject { |word| word.empty? || word.start_with?("-") }

      # The commands this command runs from its own words, each as its words: what each -exec of find runs, and the
      # command ssh sends, which a shell runs as a script.
      def runs
        case @verb
        when "find" then @words.slice_before { |word| FIND_RUNS.include?(word) }.drop(1).map { |part| part.drop(1).take_while { |word| !FIND_ENDS.include?(word) } }
        when "ssh" then remote
        else []
        end
      end

      private

      # The words after the leading reserved words, assignments, and wrappers with their options and operands.
      def command_words(words)
        rest = words.drop_while { |word| RESERVED.include?(word) || word.match?(ASSIGNMENT) }
        valued, operands = WRAPPERS[File.basename(rest.first.to_s)]
        valued ? command_words(after_options(rest.drop(1), valued).drop(operands)) : rest
      end

      # The words after the options at their start, with the value of each option that matches `valued`.
      def after_options(words, valued)
        index = 0
        index += words[index].match?(valued) ? 2 : 1 while words[index].to_s.start_with?("-")
        words.drop(index)
      end

      # The command ssh sends to its host, as a script given to a shell, when it sends one.
      def remote
        command = after_options(@words.drop(1), SSH_VALUED).drop(1)
        command.empty? ? [] : [["sh", "-c", command.join(" ")]]
      end

      def loop? = @verb == "for" && @words[2] == "in"

      def assigning
        return @leading if @words.empty?

        DECLARE.include?(@verb) ? @words.drop(1) : []
      end

      def redirected = @redirects.filter_map { |redirect| redirect.target if output?(redirect) }

      def output?(redirect)
        op = redirect.op
        OUTPUT.include?(op) || (op == ">&" && !redirect.target.to_s.match?(/\A(?:\d+|-)\z/))
      end

      def changed
        case KINDS[@verb]
        when :all then arguments
        when :last then arguments.last(1)
        when :mode then arguments.drop(1)
        when :dd then @words.grep(/\Aof=/).map { |word| word.delete_prefix("of=") }
        when :in_place then in_place
        else []
        end
      end

      # Whether the verb comes from a variable or a substitution the words do not show, so that the command may be
      # any command, and each of its arguments counts as written.
      def unknown? = @words.first.to_s.sub(HOMES, "").include?("$")

      # The files sed, perl or ruby change in place: its arguments other than its script.
      def in_place
        return [] unless @words.any? { |word| word.match?(IN_PLACE.fetch(@verb)) }

        given = scripts_after_flags
        arguments - ((given.empty? && @verb == "sed") ? arguments.first(1) : given)
      end
    end
  end
end

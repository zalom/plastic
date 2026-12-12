# frozen_string_literal: true

module Plastic
  module Hooks
    # One simple command of a shell line, from its words and its redirections: the paths it writes, the folder a cd
    # moves to, the variables it assigns and the text it passes down a pipe. Its words are read after any leading
    # reserved word such as if or do, any assignment, and any wrapper such as sudo with its options.
    class ShellCommand
      RESERVED = %w[! { } if then else elif do while until].freeze
      WRAPPERS = %w[sudo env command nohup exec builtin nice time].freeze
      DECLARE = %w[export local declare readonly typeset].freeze
      ASSIGNMENT = /\A([A-Za-z_]\w*)=(.*)\z/m
      OUTPUT = %w[> >> >| &> &>> <>].freeze
      KINDS = {
        all: %w[rm rmdir mv touch mkdir truncate unlink ln tee vi vim nvim nano emacs ed ex pico micro],
        last: %w[cp install rsync], mode: %w[chmod chown chgrp], dd: %w[dd], in_place: %w[sed perl ruby]
      }.flat_map { |kind, verbs| verbs.product([kind]) }.to_h.freeze
      IN_PLACE = { "sed" => /\A(?:-[a-zA-Z]*i|--in-place)/, "perl" => /\A-(?![rIMmCEKTxFW0])[a-zA-Z]*i/ }
        .then { |flags| flags.merge("ruby" => flags["perl"]) }.freeze
      # The flag whose next word is a script: -e or -f for sed, and -e, -c, -E or --eval for an interpreter.
      SCRIPT_FLAG = { "sed" => /\A(?:-[a-zA-Z]*[ef]|--expression|--file)\z/ }.tap { |flags| flags.default = /\A(?:--eval|-[a-zA-Z]*[ecE])\z/ }.freeze
      # A conversion of a printf format, such as %s or %-5d.
      FORMAT = /%[-+ #0-9.]*[a-zA-Z]/

      attr_reader :words, :redirects, :verb

      # The text printf prints: its format filled from its values, once for each round of them, with \n as a newline.
      def self.printed(format = "", *values)
        rounds = values.empty? ? [[]] : values.each_slice([format.scan(FORMAT).size, 1].max)
        rounds.map { |round| format.gsub(FORMAT) { round.shift.to_s } }.join.gsub("\\n", "\n")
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
      def written = [*redirected, *changed]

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
      def output = @redirects.filter_map(&:body).first || ((@verb == "printf") ? self.class.printed(*arguments) : arguments.join(" "))

      # The words after each flag that gives a script, such as the -e of ruby or of sed.
      def scripts_after_flags = @words.each_cons(2).filter_map { |flag, value| value if flag.match?(SCRIPT_FLAG[@verb]) }

      # The words after the first script a flag gives, such as the arguments of the script of sh -c.
      def after_script = @words.drop_while { |word| !word.match?(SCRIPT_FLAG[@verb]) }.drop(2)

      def arguments = @words.drop(1).reject { |word| word.empty? || word.start_with?("-") }

      private

      # The words after the leading reserved words, assignments, and wrappers with their options.
      def command_words(words)
        wrapped = false
        words.drop_while do |word|
          wrapper = WRAPPERS.include?(word)
          leading = wrapper || RESERVED.include?(word) || word.match?(ASSIGNMENT) || (wrapped && word.start_with?("-"))
          wrapped ||= wrapper
          leading
        end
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

      # The files sed, perl or ruby change in place: its arguments other than its script.
      def in_place
        return [] unless @words.any? { |word| word.match?(IN_PLACE.fetch(@verb)) }

        given = scripts_after_flags
        arguments - ((given.empty? && @verb == "sed") ? arguments.first(1) : given)
      end
    end
  end
end

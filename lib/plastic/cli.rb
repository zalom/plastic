# frozen_string_literal: true

require_relative "../plastic"
require_relative "cli/command"
require_relative "cli/table"
require_relative "cli/listing"
require_relative "cli/topics"

module Plastic
  # The command line of the kernel: finds the command that argv names in
  # TABLE, loads its class, and hands it the call.
  class CLI
    TOPICS = File.expand_path("../../docs/help", __dir__)

    # The command the words name: the longest table entry that starts argv,
    # so `node claim` wins over `node`.
    def self.find(argv, table = TABLE)
      table.keys.select { |name| starts?(argv, name.split) }.max_by(&:size)
    end

    def self.starts?(argv, words) = argv.take(words.size) == words

    # The family a command belongs to: core when no family holds it.
    def self.family_of(words) = FAMILIES.find { |_family, rows| rows.key?(words) }&.first || "core"

    # The class that runs a command, loaded only when called. The class names
    # its file: Commands::Intent::End is commands/intent/end.rb. Each segment
    # of the class path is looked up on its own scope alone, so a segment never
    # resolves through an ancestor such as Routine or CLI::Command.
    def self.tool(name, table = TABLE)
      klass, _summary = table.fetch(name)
      segments = klass.split("::")
      require_relative file_of(klass) unless loaded?(segments)
      segments.inject(Plastic) { |scope, segment| scope.const_get(segment, false) }
    end

    def self.loaded?(segments)
      segments.inject(Plastic) do |scope, segment|
        return false unless scope.const_defined?(segment, false)

        scope.const_get(segment, false)
      end
      true
    end
    private_class_method :loaded?

    def self.file_of(klass) = klass.split("::").map { |part| Plastic::Inflector.underscore(part) }.join("/")

    Context = Struct.new(:environment, :table, :topics) do
      def environment_and_table = [environment, table]

      def self.build(given) = new(environment: Command::Environment.current, table: TABLE, topics: TOPICS, **given)
    end

    # The whole of exe/plastic: find the command, hand it the rest of argv and
    # its own words. A hook reads its event from the environment's input;
    # other tools ignore it.
    def self.call(argv, **given)
      context = Context.build(given)
      dispatch(argv.empty? ? ["help"] : argv, context) do
        "plastic: no command #{argv.first(2).join(" ").inspect}; plastic help lists them"
      end
    end

    # The whole of exe/plastic: run a shipped command, list the shipped
    # commands for `plastic help`, and name a command that has no stage yet
    # instead of blaming the words the owner typed.
    def self.bin_call(argv, **given) = route(argv, Context.build(given))

    def self.route(argv, context)
      command = argv.first.to_s
      return list(argv, context) if command.empty? || %w[--help -h].include?(command)
      return help(argv, context) if command == "help"

      argv = ["version", *argv.drop(1)] if command == "--version"
      dispatch(argv, context) { "plastic #{argv.join(" ")} is not a command; run plastic help for the list" }
    end
    private_class_method :route

    # Runs the command the words name, or prints the block's line and exits 2.
    def self.dispatch(argv, context)
      environment, table = context.environment_and_table
      name = find(argv, table)
      return tool(name, table).call(argv.drop(name.split.size), words: name, environment:) if name

      environment.err.puts yield
      Command::USAGE
    end
    private_class_method :dispatch

    # The shell passes a quoted name such as "node add" as one word, so each word is split at white space.
    def self.help(argv, context)
      words = argv.drop(1).flat_map(&:split)
      return list(argv, context) if argv.one? || words.all? { |word| %w[--json --help -h].include?(word) }

      topic_or_help(words, context)
    end
    private_class_method :help

    def self.topic_or_help(words, context)
      text = Topics.new(context.topics, context.table).read(words)
      return print_topic(text, context) if text

      family = words.reject { |word| %w[--json --help -h].include?(word) }
      head = family.first
      return family_list(head, words, context) if family.one? && FAMILIES.key?(head)

      dispatch([*words, "--help"], context) { "plastic: no command #{family.join(" ").inspect}; plastic help lists them" }
    end
    private_class_method :topic_or_help

    def self.print_topic(text, context)
      context.environment.out.print text
      Command::OK
    end
    private_class_method :print_topic

    def self.family_list(family, argv, context)
      Listing.new(*context.environment_and_table).call(argv, only: family)
    end
    private_class_method :family_list

    def self.list(argv, context)
      chapters = Topics.new(context.topics, context.table).index
      Listing.new(*context.environment_and_table, chapters:).call(argv)
    end
    private_class_method :list
  end
end

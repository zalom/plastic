# frozen_string_literal: true

require "json"
require_relative "../layout"
require_relative "../store_layout"
require_relative "shell_writes"
require_relative "unpause_call"

module Plastic
  module Hooks
    # Whether the guard refuses one tool call of an agent, and why. The call is refused when it writes a file of a
    # store that is not the resources folder of an open intent or under it, or an intent record in the project tree.
    # A shell call that runs plastic unpause is refused too, as only the owner unpauses.
    # The paths come from the file tools, from a patch, or from the write forms of a shell command, and a glob is read
    # against the files on disk. A shell command whose script holds the output of a substitution the guard cannot read
    # is refused whatever it names, as Jev ruled on 12 December 2026. A shell call that runs plastic unpause is refused
    # too, as only the owner turns a paused Plastic back on.
    class GuardVerdict
      FILE_TOOLS = %w[Write Edit MultiEdit NotebookEdit].freeze
      FILE_KEYS = %i[file_path notebook_path path].freeze
      PATCH = /^\*\*\* (?:(?:Add|Update|Delete) File|Move to): (.+)$/
      CLOSED = %w[done abandoned].freeze
      GLOB = /[*?]/
      SAID = {
        record: "%{path} is an intent record in the project tree; intents live in the store, and plastic intent new makes one.",
        store: "%{path} belongs to the store, and only Plastic commands write it.",
        folder: "%{path} is in a folder that no intent owns; plastic intent new makes an intent folder.",
        closed: "%{path} belongs to a closed intent: intent %{id} is %{status}, and it keeps its files.",
        core: "%{path} is in an intent folder, and %{writer}.",
        open: "Only the resources/ folder of an open intent is open to the agent.",
        unread: "Plastic: the command runs a script made from the output of a command substitution or a process " \
          "substitution, as in bash -c \"$(...)\", eval \"$(...)\" or source <(...). The guard cannot see that output, so " \
          "it cannot tell which files the script writes. Run the command inside the substitution on its own first, " \
          "then pass the script as text."
      }.freeze
      # The writes of one tool call: the paths it writes, and the scripts it runs that the guard cannot read.
      Writes = Data.define(:paths, :unread)

      def initialize(home:, cwd:, user_home: Dir.home)
        @home = home
        @cwd = cwd
        @user_home = user_home
        @intents = {}
      end

      # The writes of one tool call: the file of a file tool, the files of a patch, or the write forms of a shell
      # command with the scripts it runs that the guard cannot read.
      def self.writes(tool, input)
        return Writes.new(paths: input.values_at(*FILE_KEYS).compact.map(&:to_s), unread: []) if FILE_TOOLS.include?(tool)

        text = command_text(input)
        return Writes.new(paths: text.scan(PATCH).flatten.map(&:strip), unread: []) if text.include?("*** Begin Patch")

        ShellWrites.new.read(text)
      end

      # The text of a shell command or a patch that a tool call gives.
      def self.command_text(input) = Array(input[:command] || input[:input] || input[:patch]).join(" ")

      # Who writes the file at `rel` inside an intent folder, in words.
      def self.writer(rel)
        named = Layout.files.find { |entry| entry.name == rel }&.writer
        return "only Plastic commands write files there" unless named

        (named == "rows") ? "Plastic prints it from the database rows" : "only #{named} writes it"
      end

      # The reason the call is refused, or nil when it passes.
      def reason(tool, input)
        input = Hash(input).transform_keys(&:to_sym)
        unpause_reason(tool, input) || write_reason(self.class.writes(tool, input))
      end

      private

      # A shell call that runs plastic unpause is refused, as only the owner unpauses.
      def unpause_reason(tool, input)
        UnpauseCall::REASON if !FILE_TOOLS.include?(tool) && UnpauseCall.runs?(self.class.command_text(input))
      end

      def write_reason(writes)
        found = writes.paths.flat_map { |path| absolute(path) }.lazy.filter_map { |full| refusal(full) }.first
        return "Plastic: #{found} #{SAID.fetch(:open)}" if found

        SAID.fetch(:unread) if writes.unread.any?
      end

      # The full paths a word names: a glob read against the files on disk, or the word itself when no file matches.
      def absolute(word)
        expanded = word.sub(%r{\A(?:~|\$HOME|\$\{HOME\})(?=/|\z)}, @user_home).sub(%r{\A\$\{?PLASTIC_HOME\}?(?=/|\z)}, @home)
        full = File.expand_path(expanded, @cwd)
        matched = full.match?(GLOB) ? Dir.glob(full.gsub("**", "*")) : []
        matched.empty? ? [full] : matched
      rescue ArgumentError
        []
      end

      def refusal(path)
        return said(:record, path:) if Layout.project_records.any? { |folder| path.include?("/#{folder}") }

        root = store_root(path)
        root && store_refusal(root, path)
      end

      # The store folder that holds `path`, or nil.
      def store_root(path)
        base = StoreLayout.projects_root(@home)
        return File.join(base, path.delete_prefix("#{base}/").split("/").first) if path.start_with?("#{base}/")

        global = StoreLayout.global_root(@home)
        global if path.start_with?(File.join(global, "store", ""))
      end

      def store_refusal(root, path)
        parts = path.delete_prefix("#{root}/").split("/")
        return said(:store, path:) unless parts.first == "store" && parts.size > 2

        intent_refusal(intents(root)[parts[1]], parts.drop(2), path)
      end

      def intent_refusal(intent, inside, path)
        return said(:folder, path:) unless intent

        status = intent["status"]
        return said(:closed, path:, id: intent["intent_id"], status:) if CLOSED.include?(status)

        said(:core, path:, writer: self.class.writer(inside.join("/"))) unless inside.first == Layout.resources_root
      end

      # The intents of the store at `root` by folder name, read from store/index.json once.
      def intents(root)
        @intents[root] ||= JSON.parse(File.read(File.join(root, "store", "index.json"))).fetch("intents", [])
          .to_h { |row| [Layout.folder_name(row["intent_id"], row["slug"]), row] }
      rescue SystemCallError, JSON::ParserError
        @intents[root] = {}
      end

      def said(key, **values) = format(SAID.fetch(key), **values)
    end
  end
end

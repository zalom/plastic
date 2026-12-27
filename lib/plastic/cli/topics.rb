# frozen_string_literal: true

module Plastic
  class CLI
    # The help chapters that name no command, one Markdown file each.
    class Topics
      def initialize(directory, table)
        @directory = directory
        @table = table
      end

      # The chapter the words name, or nothing when they name a command or no file.
      def read(words)
        return unless words.one? && !CLI.find(words, @table)

        path = File.join(@directory, "#{words.first}.md")
        File.read(path) if File.file?(path)
      end

      # Each chapter's name and the title on its first line, by name.
      def index
        Dir.glob(File.join(@directory, "*.md")).map { |path| [File.basename(path, ".md"), title(path)] }.sort
      end

      private

      def title(path) = File.foreach(path).first.to_s.delete_prefix("# ").strip
    end
  end
end

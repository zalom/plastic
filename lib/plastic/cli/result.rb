# frozen_string_literal: true

require "shellwords"

module Plastic
  class CLI
    # What one call answers: rows of label and value, the raw lines a JSON
    # answer carries, and the next: command with the because: line that
    # gives the rule behind it.
    class Result
      # The commands whose next: line keeps --project when the call named one.
      SCOPED = /\Aplastic (?:intent|next|search|graph|node|edge|doctor|sync)\b/

      attr_reader :rows, :because

      def initialize
        @rows = []
        @lines = []
        @next_step = nil
        @because = nil
      end

      def row(label, value) = @rows << [label, value]

      def line(text) = @lines << text

      def offer(command, because)
        @next_step = command
        @because = because
      end

      # The next: command. A scoped command gets --project when the call
      # named a project and the command names none.
      def next_command(project)
        step = @next_step
        return step unless project && step&.match?(SCOPED) && !step.include?("--project")

        "#{step} --project #{Shellwords.escape(project)}"
      end

      # The last lines of a text answer: next: when a command is offered, then because: when a reason is given.
      def closing_lines(project)
        [("next: #{next_command(project)}" if @next_step), ("because: #{because}" if because)].compact
      end

      # The JSON answer, with the same three parts and stable keys. A text
      # label keeps its colon; a JSON key drops it.
      def document(project)
        result = by_key
        result["output"] = @lines unless @lines.empty?
        { "result" => result, "next" => next_command(project), "because" => because }
      end

      private

      # Each row under its label without the colon; a label printed on several rows holds all its values, in order.
      def by_key
        @rows.group_by { |label, _| label.delete_suffix(":") }.transform_values do |rows|
          values = rows.map(&:last)
          values.one? ? values.first : values
        end
      end
    end
  end
end

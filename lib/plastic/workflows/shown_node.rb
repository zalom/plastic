# frozen_string_literal: true

require_relative "lines"

module Plastic
  module Workflows
    # One node as `plastic graph show` gives it, with the node it was found in and its input paths in the order given:
    # as lines to print, and as fields for a JSON answer.
    ShownNode = Data.define(:node, :found_in, :inputs) do
      # Each node of the intent, in the order the rows hold them.
      def self.all(structure, intent_id)
        found = found_ins(structure.edges(intent_id))
        paths = structure.node_inputs(intent_id).group_by(&:node_id)
        structure.nodes(intent_id).map do |node|
          id = node.id
          new(node:, found_in: found[id], inputs: paths.fetch(id, []).map(&:path))
        end
      end

      # The node each found node was found in, by the found node.
      def self.found_ins(edges) = edges.reject(&:needs?).to_h { |edge| [edge.from, edge.to] }

      # The node's line, one `input: PATH` line for each input path, then its findings.
      def lines = [Lines.node(node, found_in), *inputs.map { |path| "input: #{path}" }, *findings_lines]

      # The fields its lines show, its kind and criterion, and its findings, nil when the node has none.
      def fields
        shown = node.to_h.slice(:id, :title, :kind, :criterion, :state, :claimed_by, :deadline).transform_keys(&:to_s)
        shown.merge("found_in" => found_in, "inputs" => inputs, "findings" => (node.findings unless text.empty?))
      end

      private

      # The findings with the blank space around them taken off, empty when the node has none.
      def text = node.findings.to_s.strip

      # The first line after `findings: `, and each line after a line break indented by two spaces, so no line
      # of the text reads as a new label. A node with no findings gives no line.
      def findings_lines
        first, *rest = text.lines(chomp: true)
        first ? ["findings: #{first}", *rest.map { |line| indented(line) }] : []
      end

      # A line of text goes in by two spaces; a blank line stays an empty line, with no trailing spaces.
      def indented(line) = line.strip.empty? ? "" : "  #{line}"
    end
  end
end

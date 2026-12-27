# frozen_string_literal: true

require_relative "output"

module Plastic
  class CLI
    # The answer as one JSON document, for `--json`. Raw text waits in the
    # document's output list, and an error ends the answer with an error row.
    class JsonOutput < Output
      def json? = true

      def raw(text) = tap { result.line(text) }

      # A warning joins the lines of the document, since JSON output writes nothing to standard error.
      def warn(text) = raw(text)

      def data(label, value) = row(label, value)

      def rows(entries) = row("rows", entries.map { |label, value| { label.delete_suffix(":") => value } })

      private

      def diagnose(*_lines) = nil

      def print_answer(project)
        out.puts JSON.pretty_generate(result.document(project))
      end

      # A refusal's row also says whose step it is: "owner" or "agent".
      def error_document(message, kind, offer, step: nil)
        row("error", { "kind" => kind, "message" => message, "step" => step }.compact)
        next_step(offer.command, because: offer.because)
        flush
      end
    end
  end
end

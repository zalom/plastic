# frozen_string_literal: true

require "json"
require_relative "offer"
require_relative "../pause"
require_relative "result"

module Plastic
  class CLI
    # One place where a command's answer is printed. A result is rows of label
    # and value; every command ends with a `next:` line and the `because:` line
    # that gives the rule behind it. TextOutput prints them as lines and
    # JsonOutput, for `--json`, as one document with stable keys. Results go
    # to the output stream and diagnostics to the error stream, so a caller
    # can pipe one without the other. Nothing here colors its output.
    class Output
      # `paused` answers whether Plastic is paused when the answer prints; a paused answer offers no next: line.
      def initialize(out:, err:, paused: -> { false })
        @out = out
        @err = err
        @paused = paused
        @result = Result.new
        @flushed = false
      end

      def json? = false

      # Help prints only the help, so a paused Plastic adds no because: line to it.
      def without_pause_note = tap { @paused = -> { false } }

      def flushed? = @flushed

      def flush_rows(_project = nil) = self

      def row(label, value) = tap { @result.row(label, value) }

      def rows(entries) = tap { entries.each { |label, value| row(label, value) } }

      # Data belongs to a JSON answer; a text answer says the same in its lines.
      def data(_label, _value) = self

      def next_step(command, because:) = tap { @result.offer(command, because) }

      # Prints the answer once. `project` is the store the call named, so a
      # scoped next: command keeps it.
      def flush(project = nil)
        return self if @flushed

        @flushed = true
        @result.offer(nil, Pause::SENTENCE) if @paused.call
        print_answer(project)
        self
      end

      def document(value)
        @out.puts JSON.pretty_generate(value)
        @flushed = true
        self
      end

      def usage(message, banner)
        diagnose("plastic: #{message}", banner)
        error_document(message, "usage", Offer.none(message))
      end

      # The line under a refusal: whose step it is, and what to do about it.
      STEP_LINES = {
        "owner" => "This step belongs to the owner. Stop and ask; do not retry with a flag.",
        "agent" => "This step belongs to the agent. Do what the refusal asks, or run the next: line; do not retry with a flag."
      }.freeze

      def refused(message, offer = Offer.none(message), step: "agent")
        diagnose("plastic: refused, #{message}", STEP_LINES.fetch(step))
        error_document(message, "refused", offer, step:)
      end

      def failed(message, offer = Offer.none(message), source: nil)
        diagnose("plastic: #{message}")
        error_document(source ? "#{source}: #{message}" : message, "failed", offer)
      end

      # Writes one line to standard error, beside the result.
      def warn(text) = tap { diagnose(text) }

      private

      attr_reader :out, :result

      # Flushes the output first, so one pipe for both streams keeps the order of the lines.
      def diagnose(*lines)
        @out.flush
        @err.puts(*lines)
      end

      def error_document(_message, _kind, offer, **) = offer.apply(self)
    end
  end
end

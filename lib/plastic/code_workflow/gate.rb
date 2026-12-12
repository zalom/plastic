# frozen_string_literal: true

require_relative "../workflow"
require_relative "../errors"

module Plastic
  class CodeWorkflow < Workflow
    # A check that stops the call unless its pass: lambda holds. It prints
    # its reason as a refusal, exit 3, or as a failure, exit 1. A refusal with
    # owner: true is the owner's step; any other refusal is the agent's.
    Gate = Data.define(:reason, :stops, :pass, :offers, :because, :words, :owner) do
      def initialize(words: nil, owner: nil, **rest) = super

      # The gate a workflow declares. An option it does not know, a stop that is neither
      # :refusal nor :failure, or the owner mark on a failure raises Invalid with the workflow's name.
      def self.declared(flow, reason, rule)
        unknown = rule.keys - GATE_OPTIONS
        raise Invalid, "#{flow}: unknown gate option #{unknown.join(", ")}" if unknown.any?

        stops = rule.fetch(:stops)
        raise Invalid, "#{flow}: a gate stops as :refusal or :failure" unless STOPS.include?(stops)
        raise Invalid, "#{flow}: only a refusal gate takes owner:" if rule[:owner] && stops != :refusal

        new(reason, stops, rule.fetch(:pass), *rule.values_at(:offers, :because, :words, :owner))
      end

      def name = "gate"

      def templates = [reason, offers, because].compact

      def call(ctx, workflow)
        return if pass.call(ctx)

        next_command, why = [offers, because].map { |template| template && ctx.fill(template) }
        raise stopped(ctx.fill(reason), next_command:, because: why, source: "#{workflow.key}, #{name}")
      end

      def stop = (stops == :refusal) ? Refused : Failed

      private

      def stopped(message, **rest) = (stop == Refused) ? Refused.new(message, owner:, **rest) : Failed.new(message, **rest)
    end
  end
end

# frozen_string_literal: true

require_relative "../workflow"
require_relative "../errors"

module Plastic
  class CodeWorkflow < Workflow
    # A check that stops the call unless its pass: lambda holds. It prints
    # its reason as a refusal, exit 3, or as a failure, exit 1. A refusal with
    # owner: true is the owner's step; any other refusal is the agent's.
    Gate = Data.define(:reason, :stops, :pass, :offers, :because, :words, :owner) do
      def initialize(words: nil, owner: false, **rest) = super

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

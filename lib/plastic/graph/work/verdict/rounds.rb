# frozen_string_literal: true

require_relative "../../rows/verdict"

module Plastic
  module Graph
    module Work
      class Verdict
        # The review rounds of one intent: the three rounds every intent has, plus one for each `granted` line of its work log.
        # A `handed_over` line is the owner's word that a follow-up intent takes over the last gap, and a `closed_by_owner` line
        # the owner's word that the work is done; each holds until a later grant.
        class Rounds
          GRANT_KIND = "granted"
          HANDOVER_KIND = "handed_over"
          CLOSE_KIND = "closed_by_owner"
          OWNER_KINDS = [GRANT_KIND, HANDOVER_KIND, CLOSE_KIND].freeze

          def initialize(retrieval, intent_id)
            @retrieval = retrieval
            @intent_id = intent_id
          end

          def granted = owner_lines.count { |line| line.kind == GRANT_KIND }

          def allowed = Verdict::ROUNDS + granted

          def used = @retrieval.structure.verdicts(@intent_id).size

          def left? = used < allowed

          def handed_over? = last_owner_kind == HANDOVER_KIND

          def closed_by_owner? = last_owner_kind == CLOSE_KIND

          private

          def last_owner_kind = owner_lines.last&.kind

          def owner_lines = @retrieval.structure.work_log(@intent_id).select { |line| OWNER_KINDS.include?(line.kind) }
        end
      end
    end
  end
end

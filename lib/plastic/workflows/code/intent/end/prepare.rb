# frozen_string_literal: true

require_relative "../end"
require_relative "../../../../code_workflow"
require_relative "../../../../graph/work/completion/check"
require_relative "../../../../graph/work/completion/review"
require_relative "../../../../graph/knowledge/store_folder"
require_relative "../../../delivery_ownership"
require_relative "../../../pull_request_template"
require_relative "../../../review_round"

module Plastic
  module Workflows
    module Code
      module Intent
        class End
          # Reads what closing an intent needs: the rows, the judge's verdict, outcome.md and, by the review setting, the pull request.
          class Prepare < CodeWorkflow
            summary "Reads what closing the intent needs: the rows, the verdict, outcome.md and the review."
            sets :intent, :closed, :problem, :requirements, :judged, :used_up, :rounds_open, :awaiting_approval, :intent_folder, :delivery_recorded, :delivery_found, :approval_found, :template_found, :missing

            read "read the intent" do |context|
              context[:intent] = context.retrieval.intent(context.intent_id)
              context[:closed] = context.intent&.status == "done"
            end

            gate "no intent %{intent_id} in this store", stops: :failure, pass: ->(context) { !context.intent.nil? }
            gate "intent %{intent_id} is not open or in progress", stops: :refusal,
              pass: ->(context) { context.closed || Plastic::Graph::Knowledge::Intent::OPEN.include?(context.intent.status) }

            read "check delivery ownership" do |context|
              context[:problem] = DeliveryOwnership.problem(context)
            end

            gate "%{problem}", stops: :refusal,
              words: "another live session holds a node claim of the intent",
              pass: ->(context) { context.problem.nil? }

            read "check the completion records" do |context|
              context[:intent_folder] = context.intent.dir
              context[:requirements] = []
              context[:judged] = true
              context[:used_up] = false
              context[:rounds_open] = false
              context[:awaiting_approval] = false
              context[:delivery_recorded] = false
              context[:missing] = ""
              context[:delivery_found] = context[:approval_found] = context[:template_found] = ""
              record_facts(context) unless context.closed
            end

            NOT_JUDGED = "No accepted review counts yet."

            def self.record_facts(context)
              intent_id = context.intent_id
              check = Plastic::Graph::Work::Completion::Check.new(context.retrieval, intent_id, folder: Plastic::Graph::Knowledge::StoreFolder.new(context.scope.root))
              context[:requirements] = check.record_problems + (review_required?(context) ? pull_request_problems(check, intent_id) : [])
              review_facts(context)
              verification_facts(context, check.verification)
            end

            def self.verification_facts(context, verification)
              context[:delivery_recorded] = verification.delivery_recorded?
              found_facts(context, verification)
              context[:awaiting_approval] = review_required?(context) && ready_for_approval?(context) && !verification.approved?
            end

            def self.found_facts(context, verification)
              context[:delivery_found] = verification.delivery_finding
              context[:approval_found] = approval_found(verification)
              context[:template_found] = PullRequestTemplate.fact(context.scope, context.intent)
            end

            def self.approval_found(verification)
              found = verification.rejected("Approved")
              found ? "outcome.md says '#{found}', which is not an approval in the form 'Approved: <person> on <YYYY-MM-DD>'; " : ""
            end

            # The owner's word stands in for the verdict once the review rounds are used.
            def self.review_facts(context)
              review = Plastic::Graph::Work::Completion::Review.of(context)
              used_up = review.used_up?
              owner_close = context.owner && used_up
              context[:rounds_open] = !used_up
              context[:judged] = owner_close || review.settled?
              context[:used_up] = used_up && !owner_close && !review.handed_over?
              context[:missing] = missing(context)
            end

            def self.missing(context) = (context.requirements + (context.judged ? [] : [NOT_JUDGED])).join(" ")

            def self.review_required?(context)
              context.settings.config.choice(%w[review pull_request], default: "off", allowed: %w[required off]) == "required"
            end

            def self.pull_request_problems(check, intent_id)
              check.verification.pull_request? ? [] : ["Record the pull request with #{Plastic::Graph::Knowledge::OutcomeForm.note_commands("Pull request", intent_id)}."]
            end

            def self.ready_for_approval?(context) = context.requirements.empty? && context.judged

            gate "intent %{intent_id} still has a review round left or holds an accepted review; the owner's close needs the rounds used", stops: :refusal, owner: true,
              pass: ->(context) { !context.owner || !context.rounds_open }
            gate ReviewRound::MESSAGE, stops: :refusal, owner: true,
              pass: ->(context) { !context.used_up }
            gate "the pull request of intent %{intent_id} waits for the person's approval; %{approval_found}record it with plastic intent note %{intent_id} '<person> on <YYYY-MM-DD>' --kind Approved once they approve",
              stops: :refusal, owner: true, pass: ->(context) { !context.awaiting_approval }

            def self.verified?(context) = context.delivery_recorded

            outcome :closed, if: ->(context) { context.closed }, found_by: "read the intent",
              offers: "plastic next", because: "intent %{intent_id} is already done"
            outcome :agent_needed, if: ->(context) { !context.requirements.empty? || !context.judged }, because: "the intent still needs records or a verdict before it can end"
            outcome :unverified, if: ->(context) { !verified?(context) }, because: "the delivery of the work is not recorded yet"
            outcome :ready, because: "the records, the verdict and the delivery are in place"
          end
        end
      end
    end
  end
end

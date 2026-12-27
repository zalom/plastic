# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Intent
      # Removes a report recorded by mistake with `plastic intent report`: the rows that hold it, its line under
      # `## Reports` in the outcome, and its file, which `--to-tmp` moves to resources/tmp/ instead of deleting it. The
      # work log keeps the `reported` line and gains a `removed` line with the reason; a closed intent also gets an
      # `amended` line, for its changed outcome or, when the outcome no longer listed the report, for the file.
      class Unreport < Routine
        intent_subject
        argument :path, label: "PATH", text: "the recorded report under resources/output/reports/, as a path inside the intent folder or as its absolute path"
        option :reason, switch: "--reason TEXT", required: true, text: "why the report is removed, kept on the removed line of the work log"
        option :to_tmp, switch: "--to-tmp", default: false, text: "move the file to resources/tmp/ instead of deleting it"
        previews paths: %i[path]
        reads :work
        writes :work, :knowledge, :retrieval
        prints :intent

        workflow :code_unreport_intent, next: :noop
      end
    end
  end
end

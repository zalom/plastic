# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Document
      # Fetches requested qualified documents in the exact request order.
      class Batch < Routine
        works_when_paused
        argument :references, label: "REF", text: "one or more plastic://STORE/INTENT/PATH?revision=SHA256 references", rest: true
        reads :knowledge, :retrieval

        workflow :code_batch_documents, next: :noop
      end
    end
  end
end

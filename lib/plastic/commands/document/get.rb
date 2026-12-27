# frozen_string_literal: true

require_relative "../../routine"

module Plastic
  module Commands
    module Document
      # Fetches the current text of one document by its qualified reference.
      class Get < Routine
        works_when_paused
        argument :reference, label: "REF", text: "plastic://STORE/INTENT/PATH?revision=SHA256"
        option :passage, switch: "--passage N", text: "one-based bounded passage position"
        reads :knowledge, :retrieval

        workflow :code_get_document, next: :noop
      end
    end
  end
end

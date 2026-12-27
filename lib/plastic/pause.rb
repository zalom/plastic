# frozen_string_literal: true

module Plastic
  # Whether Plastic is paused: the one reader and writer of the paused setting. A home that never paused, or whose
  # settings cannot be read, reads as not paused.
  class Pause
    KEY = "paused"

    # The sentence every refusal and every answer gives while Plastic is paused.
    SENTENCE = "Plastic is paused: carry on with the task without Plastic. `plastic unpause` turns it back on, and `plastic search TERMS` still reads the record of work."

    def initialize(config)
      @config = config
    end

    def on? = @config.flag([KEY], default: false)

    def set(paused) = @config.set(KEY, paused)
  end
end

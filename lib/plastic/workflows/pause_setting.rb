# frozen_string_literal: true

require_relative "config_settings"
require_relative "../pause"

module Plastic
  module Workflows
    # What plastic pause and plastic unpause share: they write the one paused setting, and refuse when config.yml
    # was edited by hand after it was printed from the settings.
    module PauseSetting
      HAND_EDITED = "config.yml changed after it was printed from the settings, or it cannot be read"

      # Declares the steps of a workflow that sets paused to the given value.
      def sets_the_pause(paused)
        sets :problem, :saved
        read("check the config file") { |context| context[:problem] = ConfigSettings.new(context).problem }
        gate "%{problem}", stops: :refusal, owner: true, offers: "plastic config set KEY VALUE", because: "the file was edited by hand",
          words: HAND_EDITED, pass: ->(context) { context.problem.nil? }
        writes_the_pause(paused)
      end

      private

      def writes_the_pause(paused)
        step "write the setting", done: ->(context) { context.saved },
          changes: { home: "The paused setting is written to the settings rows in plastic.db, and config.yml is printed from them" } do |context|
          Plastic::Pause.new(context.settings.config).set(paused)
          context[:saved] = true
          context.row("paused:", paused.to_s)
        end
      end
    end
  end
end

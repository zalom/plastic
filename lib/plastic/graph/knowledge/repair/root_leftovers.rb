# frozen_string_literal: true

require "fileutils"
require_relative "../../../layout"

module Plastic
  module Graph
    module Knowledge
      module Repair
        # The entries at the root of a store folder that the layout names as a leftover of an older release and marks
        # remove, such as roadmaps/, config.yml and resources/. A repair of every intent removes each one that exists.
        # An entry the layout marks keep or import stays, and an entry the layout does not name is left to the doctor.
        # The removal waits for the setting repair.remove_root_entries, which is off by default: with it off, the repair
        # removes nothing and prints one left line for each entry, which names the setting.
        class RootLeftovers
          ON = "plastic config set repair.remove_root_entries true"
          WHY = "the removal of old store-root entries is off; #{ON} turns it on".freeze

          def initialize(folder, remove: false)
            @folder = folder
            @remove = remove
          end

          # The names, relative to the store folder, that a repair removes; a folder ends with a slash.
          def removals = (@removals ||= Layout.store_root_legacy.select { |entry| entry.repair == "remove" }.map(&:name).select { |name| present?(name) })

          # With the setting off, each removal is left and named with the setting; an entry the layout does not name
          # is left to the doctor, so a repair leaves no line about one.
          def left = @remove ? [] : removals.map { |name| "left #{name} (#{WHY})" }

          def preview = @remove ? removals.map { |name| "preview: remove #{name}" } : []

          def call
            return left unless @remove

            removals.each { |name| FileUtils.rm_rf(@folder.path(name.chomp("/"))) }
            removals.map { |name| "removed #{name}" }
          end

          private

          # A name with a closing slash names a folder, and any other name a file.
          def present?(name)
            path = @folder.path(name.chomp("/"))
            name.end_with?("/") ? File.directory?(path) : File.file?(path)
          end
        end
      end
    end
  end
end

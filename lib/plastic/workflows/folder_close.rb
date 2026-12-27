# frozen_string_literal: true

module Plastic
  module Workflows
    # The step that follows the close of an intent when the store keeps its work in the database only (store.keeps): the folder of
    # the closed intent is read into rows, checked against them and removed. A file that differs from its row keeps the folder,
    # and the close stands.
    module FolderClose
      module_function

      def call(context)
        work = context.work
        return unless work.database_only?

        run = work.import_folders(only: context.intent_id)
        run.lines.each { |line| context.print(line) } unless run.idle?
      end
    end
  end
end

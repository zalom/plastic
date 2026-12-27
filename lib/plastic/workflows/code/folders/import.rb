# frozen_string_literal: true

require_relative "../../../code_workflow"

module Plastic
  module Workflows
    module Code
      # The workflows of the commands that work on the intent folders of a store.
      module Folders
        # Takes the folders of closed intents into the rows, checks every file against its row, and removes them. With --dry-run it
        # does the same in a disposable copy and prints the counts a real run would.
        class Import < CodeWorkflow
          clear_declarations
          summary "Takes the folders of closed intents into the rows and removes them once every file is checked against its row."

          sets :lines, :problem

          DRY_RUN = ->(context) { context.dry_run }

          # The refusal text: the files to name and the promise that nothing was removed, empty when every file matched.
          def self.problem_text(problems)
            return "" if problems.empty?

            ["files that no row holds, or whose bytes differ from their row, nothing was removed:", *problems].join("\n")
          end

          def self.import(context)
            run = context.work.import_folders(dry_run: context.dry_run)
            context[:problem] = problem_text(run.problems)
            context[:lines] = run.lines.map { |line| DRY_RUN.call(context) ? "preview: #{line}" : line }
          end

          step "read the folders of closed intents into rows, check them and remove them", done: ->(context) { !context.lines.nil? },
            changes: { databases: "The files of closed intents are read into rows, text into documents and the rest whole into sqlar",
                       store: "The files and folders of closed intents are removed once every file matches its row; a dry run changes a disposable copy only" } do |context|
            import(context)
          end

          gate "%{problem}", stops: :refusal,
            words: "a file of a closed intent has no row, or differs from it",
            pass: ->(context) { context.problem.to_s.empty? }

          read "say what was imported" do |context|
            Array(context.lines).each { |line| context.print(line) }
          end

          outcome :done, offers: "plastic next", because: "the rows hold the files of every closed intent"
        end
      end
    end
  end
end

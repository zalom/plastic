# frozen_string_literal: true

require_relative "worktree"

module Plastic
  module Workflows
    # The words of the steps that close an intent's code worktree and its merged branch, and the facts they name.
    # Plastic runs no version control command: the agent runs these steps, the way it makes the worktree that
    # `intent start` names.
    module WorktreeClose
      FACTS = %i[worktree_repo worktree_path worktree_branch].freeze

      HOW = "Use version control, such as Git, as the project's AGENTS.md or CLAUDE.md defines it, " \
        "or as the project's history shows when neither does."

      REMOVE = "Remove the worktree of intent %{intent_id} at %{worktree_path} from the repository at %{worktree_repo}. " \
        "Version control refuses a worktree with uncommitted changes: keep it, never force the removal, and name it to the owner as a stop."

      DELETE = "Delete the branch %{worktree_branch} of the repository at %{worktree_repo} once it is merged. " \
        "Version control refuses a branch that is not merged: keep it, never force the deletion, and name it to the owner as a stop. " \
        "#{HOW} Plastic runs no version control command.".freeze

      EACH = "Remove each worktree listed above from its repository, and delete its branch once it is merged. " \
        "Version control refuses a worktree with uncommitted changes and a branch that is not merged: keep it, never force it, " \
        "and name it to the owner as a stop. #{HOW} Plastic runs no version control command, and the closed intent stays as it is.".freeze

      module_function

      # Sets the three facts from a Worktree, or to nil when the intent has none.
      def read(context, worktree)
        context[:worktree_repo] = worktree&.repo
        context[:worktree_path] = worktree&.path
        context[:worktree_branch] = worktree&.branch
      end
    end
  end
end

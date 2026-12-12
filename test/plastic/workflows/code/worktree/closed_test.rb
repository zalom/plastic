# frozen_string_literal: true

require_relative "../../../../test_helper"
require_relative "../../../../../lib/plastic/workflows/code/worktree/closed"

# The line of one worktree that a closed intent left.
class ClosedWorktreesTest < Plastic::TestCase
  def test_a_line_names_the_folder_the_branch_the_repository_the_store_and_the_intent
    row = Plastic::Workflows::Code::Worktree::Closed::Left.new(store: "blog", intent_id: "7", title: "Ship", status: "abandoned", repository: "/r",
      worktree: "/r/.claude/worktrees/7--ship", branch: "plastic/7--ship")

    assert_equal "worktree: /r/.claude/worktrees/7--ship, branch plastic/7--ship, repository /r, store blog, intent 7 Ship, abandoned", row.line
  end
end

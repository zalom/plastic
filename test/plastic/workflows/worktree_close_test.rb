# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/workflows/worktree_close"

# The facts and the words of the steps that close a worktree and its merged branch.
class WorktreeCloseTest < Plastic::TestCase
  def read(worktree) = {}.tap { |facts| Plastic::Workflows::WorktreeClose.read(facts, worktree) }

  def test_a_worktree_gives_its_repository_folder_and_branch
    worktree = Plastic::Workflows::Worktree.new(repo: "/r", path: "/r/.claude/worktrees/1--a", branch: "plastic/1--a")

    assert_equal({ worktree_repo: "/r", worktree_path: "/r/.claude/worktrees/1--a", worktree_branch: "plastic/1--a" }, read(worktree))
  end

  def test_no_worktree_gives_no_value
    assert_equal({ worktree_repo: nil, worktree_path: nil, worktree_branch: nil }, read(nil))
  end

  def test_the_steps_for_a_listing_say_that_a_closed_intent_stays_as_it_is
    assert_includes Plastic::Workflows::WorktreeClose::EACH, "the closed intent stays as it is"
  end
end

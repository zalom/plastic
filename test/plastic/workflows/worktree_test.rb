# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/workflows/worktree"

class WorkflowWorktreeTest < Plastic::TestCase
  Intent = Struct.new(:intent_id, :slug)
  Scope = Struct.new(:slug, :projects)

  def worktree(projects, slug: "plastic") = Plastic::Workflows::Worktree.of(Scope.new(slug, projects), Intent.new("413", "auto-id"))

  def test_a_registered_repo_gives_the_path_and_branch
    found = worktree({ "plastic" => "/r/plastic" })

    assert_equal ["/r/plastic", "/r/plastic/.claude/worktrees/413--auto-id", "plastic/413--auto-id"], [found.repo, found.path, found.branch]
  end

  def test_a_store_with_no_project_has_no_worktree
    assert_nil worktree({}, slug: "global")
  end

  def test_an_empty_project_path_has_no_worktree
    assert_nil worktree({ "plastic" => "" })
  end

  def test_no_scope_has_no_worktree
    assert_nil Plastic::Workflows::Worktree.of(nil, Intent.new("1", "a"))
  end
end

# A worktree of an intent in a store other than the call's own.
class WorkflowWorktreeOtherStoreTest < Plastic::TestCase
  Intent = Struct.new(:intent_id, :slug)
  Scope = Struct.new(:slug, :projects)

  def test_a_named_store_gives_the_worktree_in_the_repository_of_that_store
    scope = Scope.new("global", { "blog" => "/r/blog" })
    found = Plastic::Workflows::Worktree.of(scope, Intent.new("2", "post"), "blog")

    assert_equal ["/r/blog", "/r/blog/.claude/worktrees/2--post", "plastic/2--post"], [found.repo, found.path, found.branch]
  end
end

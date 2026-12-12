# frozen_string_literal: true

require "json"
require "fileutils"
require "tmpdir"
require_relative "../../../test_helper"
require_relative "../../../../lib/plastic/commands/worktree/closed"

# `worktree closed` lists the worktree folders that done or abandoned intents left on disk, with the steps that close
# each. It reads the rows and the disk, and changes nothing.
class WorktreeClosedTest < Plastic::TestCase
  STEP = "1. Remove each worktree listed above from its repository, and delete its branch once it is merged."
  NOTHING = "because: no done or abandoned intent left a worktree\n"

  def closed(*flags) = plastic("worktree", "closed", *flags, table: Plastic::CLI::TABLE)

  def repo = File.join(@home, "repo")

  # An intent with `status` whose worktree folder is on disk in the repository of the global store; returns the folder.
  def left(status)
    register_repo
    intent = open_intent("Alpha", status:)
    File.join(repo, ".claude", "worktrees", "#{intent.intent_id}--#{intent.slug}").tap { |path| FileUtils.mkdir_p(path) }
  end

  def test_a_done_intent_whose_worktree_is_on_disk_is_listed_with_the_steps_that_close_it
    path = left("done")

    assert_call closed, code: 0, err: "",
      out: ["worktree: #{path}, branch plastic/1--alpha, repository #{repo}, store global, intent 1 Alpha, done\n", STEP,
        "because: the agent closes the worktrees that closed intents left"]
  end

  def test_an_abandoned_intent_whose_worktree_is_on_disk_is_listed
    left("abandoned")

    assert_call closed, code: 0, err: "", out: ["store global, intent 1 Alpha, abandoned\n", STEP]
  end

  def test_an_intent_in_progress_is_not_listed_even_with_its_worktree_on_disk
    left("in_progress")

    assert_call closed, code: 0, err: "", out: NOTHING
  end

  def test_a_done_intent_whose_worktree_is_gone_is_not_listed
    register_repo
    open_intent("Alpha", status: "done")

    assert_call closed, code: 0, err: "", out: NOTHING
  end

  def test_a_store_with_no_repository_lists_nothing
    open_intent("Alpha", status: "done")

    assert_call closed, code: 0, err: "", out: NOTHING
  end

  def test_the_json_answer_carries_each_worktree
    path = left("done")

    assert_equal [{ "store" => "global", "intent_id" => "1", "title" => "Alpha", "status" => "done", "repository" => repo,
                    "worktree" => path, "branch" => "plastic/1--alpha" }], JSON.parse(closed("--json").out).dig("result", "worktrees")
  end

  def test_the_listing_changes_no_row_and_no_folder
    path = left("done")

    closed

    assert_equal ["done", true], [retrieval.intent("1").status, File.directory?(path)]
  end

  def test_several_named_stores_are_read_in_the_order_named
    left("done")
    blog = Dir.mktmpdir
    File.write(File.join(@plastic_home, "projects.yml"), "projects:\n  global:\n    path: #{repo}\n  blog:\n    path: #{blog}\n")
    Plastic::Graph.create(home: @plastic_home, store: "blog")
    Plastic::Graph.open(home: @plastic_home, store: "blog").work.write_intent(title: "Beta", status: "abandoned")
    FileUtils.mkdir_p(File.join(blog, ".claude", "worktrees", "1--beta"))

    out = closed("--stores", "blog,global").out

    assert_equal ["store blog, intent 1 Beta, abandoned", "store global, intent 1 Alpha, done"], out.scan(/store \w+, intent 1 \w+, \w+/)
  end

  def test_stores_and_a_project_together_are_a_usage_error
    File.write(File.join(@plastic_home, "projects.yml"), "projects:\n  blog:\n    path: #{Dir.mktmpdir}\n")

    assert_call closed("--stores", "global", "--project", "blog"), code: 2, out: "", err: /--stores names the stores; --project does not apply/
  end
end

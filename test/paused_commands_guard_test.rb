# frozen_string_literal: true

require_relative "test_helper"
require "plastic/cli"

# A command of the CLI table is either open while Plastic is paused or refused, and the test says which. A command added
# to the table and left out of both lists fails here, so nobody adds one without deciding what a pause does to it.
class PausedCommandsGuardTest < Minitest::Test
  OPEN = [
    "version", "doctor", "install", "update", "status", "next", "search",
    "pause", "unpause", "intent show", "intent brief", "intent judge", "project list", "project load", "project links",
    "config list", "config get", "store backup", "store backup list", "store migration list", "store sync up", "store sync down",
    "document get", "document batch", "architecture status", "architecture refresh",
    "graph check", "graph lapsed", "graph ready", "graph resume", "graph show", "worktree closed", "chat list"
  ].freeze

  REFUSED = [
    "intent abandon", "intent end", "intent new", "intent start", "intent auto", "intent park", "intent rule", "intent revise",
    "intent note", "intent outcome", "intent report", "intent unreport", "intent approve", "intent verdict", "intent grant",
    "intent handover", "intent spec", "intent discover", "intent context", "intent link", "intent unlink", "intent archive",
    "intent repair", "intent unarchive", "init", "uninstall", "rollback", "console", "config", "config set", "project new", "session note", "store backup purge", "store backup restore", "store folders import",
    "store migration down", "store migration purge", "node add", "node remove", "node claim", "node renew", "node release",
    "node done", "node fail", "node ask", "node impede", "node resolve", "edge add", "edge remove",
    "hook start", "hook prompt", "hook stop", "hook end", "hook guard"
  ].freeze

  def table = Plastic::CLI::TABLE.keys

  # The commands of the table that neither list names.
  def unlisted(names, open, refused) = names - open - refused

  # The names on the lists that the table lacks, and the names on both lists.
  def stale(names, open, refused) = (open + refused) - names

  def doubled(open, refused) = open & refused

  def declared_open = table.select { |name| Plastic::CLI.tool(name).works_when_paused? }

  def test_the_table_is_read_from_the_disk_and_is_not_empty
    refute_empty table
  end

  def test_every_command_of_the_table_is_on_a_list
    assert_empty unlisted(table, OPEN, REFUSED)
  end

  def test_no_list_names_a_command_the_table_lacks
    assert_empty stale(table, OPEN, REFUSED)
  end

  def test_no_command_is_on_both_lists
    assert_empty doubled(OPEN, REFUSED)
  end

  def test_the_open_list_is_what_the_classes_declare_with_works_when_paused
    assert_equal OPEN.sort, declared_open.sort
  end

  def test_the_detector_catches_a_command_on_no_list
    assert_equal ["brand new"], unlisted(["a", "brand new"], ["a"], [])
  end

  def test_the_detector_leaves_a_command_on_one_list_alone
    assert_empty unlisted(["a", "b"], ["a"], ["b"])
  end
end

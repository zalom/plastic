# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/cli/wiring"

# The sync settings the graphs of a home open with carry where the store keeps its work.
class WiringKeepsTest < Plastic::TestCase
  include ConfigHomes

  def test_the_graphs_of_a_home_with_no_setting_keep_the_database_and_the_disk
    sync = Plastic::Wiring.sync(@plastic_home)

    assert_equal ["database_and_disk", false], [sync.keeps, sync.database_only?]
  end

  def test_the_graphs_carry_the_setting_that_keeps_the_database_only
    seed_config(@plastic_home, "global:\n  store:\n    keeps: database_only\n")

    assert_predicate Plastic::Wiring.sync(@plastic_home), :database_only?
  end

  def test_a_value_of_the_keeps_setting_that_is_not_one_of_the_two_reads_as_the_default
    seed_config(@plastic_home, "global:\n  store:\n    keeps: everywhere\n")

    assert_equal "database_and_disk", Plastic::Wiring.sync(@plastic_home).keeps
  end

  def test_sync_settings_with_none_keep_the_database_and_the_disk
    refute_predicate Plastic::Graph::Knowledge::SyncSettings.none, :database_only?
  end

  def test_a_store_folder_asks_its_sync_settings_whether_it_keeps_the_database_only
    only = Plastic::Graph::Knowledge::SyncSettings.none.with(keeps: "database_only")

    assert_predicate Plastic::Graph::Knowledge::StoreFolder.new(store_root, sync: only), :database_only?
    refute_predicate folder, :database_only?
  end
end

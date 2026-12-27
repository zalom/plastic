# frozen_string_literal: true

require_relative "../../test_helper"

class ConfigDefaultsTest < Plastic::TestCase
  def test_the_store_keeps_both_the_database_and_the_disk_unless_the_setting_says_otherwise
    assert_equal "database_and_disk", Plastic::Wiring.config(@plastic_home).value("store.keeps")
  end

  def test_the_store_keeps_setting_names_the_two_values_it_takes
    assert_equal %w[database_and_disk database_only], Plastic::Config::Defaults::CHOICES.fetch("store.keeps")
  end
end

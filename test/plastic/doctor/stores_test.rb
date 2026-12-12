# frozen_string_literal: true

require "yaml"
require_relative "../../test_helper"
require_relative "../../../lib/plastic/doctor/stores"

# The stores whose store checks the doctor runs: the one that --project names, else the global store and every
# project store.
class DoctorStoresTest < Plastic::TestCase
  def setup
    super
    FileUtils.mkdir_p(@plastic_home)
    projects = %w[alpha beta].to_h { |slug| [slug, { "path" => File.join(@home, slug) }] }
    File.write(File.join(@plastic_home, "projects.yml"), YAML.dump("projects" => projects))
  end

  def scope(slug = nil) = Plastic::Scope.new(env: { "PLASTIC_HOME" => @plastic_home }, home: @home, slug:, directory: @home)

  def test_with_no_named_store_the_checks_cover_the_global_store_and_every_project_store
    assert_equal %w[global alpha beta], Plastic::Doctor.stores(scope)
  end

  def test_a_named_store_is_the_only_store_the_checks_cover
    assert_equal %w[beta], Plastic::Doctor.stores(scope("beta"))
  end
end

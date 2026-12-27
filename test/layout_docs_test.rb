# frozen_string_literal: true

require "minitest/autorun"
require_relative "../tools/layout_docs"

# docs/help/intent-folder.md is generated from lib/plastic/layout.yml.
class LayoutDocsTest < Minitest::Test
  def test_the_docs_page_is_the_page_built_from_the_layout
    assert_equal LayoutDocs.page, File.read(LayoutDocs::PAGE), "run ruby bin/layout-docs"
  end

  def test_the_page_names_every_core_file_every_legacy_name_and_every_root_entry
    names = Plastic::Layout.core_names + Plastic::Layout.legacy.map(&:name) + Plastic::Layout.store_root_allowed.map(&:name) + Plastic::Layout.store_root_legacy.map(&:name)

    assert_empty(names.reject { |name| LayoutDocs.page.include?("`#{name}`") })
  end

  def test_the_page_names_every_entry_of_the_store_folder
    names = (Plastic::Layout.store_folder_allowed + Plastic::Layout.store_folder_legacy).map(&:name)

    assert_empty(names.reject { |name| LayoutDocs.page.include?("`store/#{name}`") })
  end

  def test_the_page_gives_the_reason_of_each_kind_of_amendment
    reasons = %i[rename move remove revision link].map { |kind| Plastic::Layout.amendment_reason(kind) }

    assert_empty(reasons.reject { |reason| LayoutDocs.page.include?(reason) })
  end

  def test_a_changed_page_fails_the_comparison
    refute_equal LayoutDocs.page, "#{LayoutDocs.page}edited"
  end

  def test_building_leaves_the_page_as_it_is
    before = File.read(LayoutDocs::PAGE)
    LayoutDocs.build

    assert_equal before, File.read(LayoutDocs::PAGE)
  end

  def test_plastic_md_carries_no_layout_section
    refute_includes File.read(File.join(LayoutDocs::ROOT, "PLASTIC.md")), "layout:start"
  end
end

# frozen_string_literal: true

require_relative "../../command_reference_helper"

class CommandReferenceBuildTest < Minitest::Test
  include CommandReferenceHelper

  def test_two_builds_return_equal_hashes
    assert_equal CommandReferenceHelper.files, CommandReference::Build.new(CommandReferenceHelper::ROOT).files
  end

  # A directory counts only as a whole path, so a checkout at /work does not match the words commands/worktree.
  def whole_path(directory) = %r{(?<![\w.-])#{Regexp.escape(directory)}(?![\w-]|\.\w)}

  def test_no_built_text_holds_the_root_or_the_home_directory
    CommandReferenceHelper.files.each do |path, body|
      refute_match whole_path(CommandReferenceHelper::ROOT), body, path
      refute_match whole_path(Dir.home), body, path
    end
  end

  def test_a_directory_matches_as_a_whole_path
    assert_equal [true, true], ["see /work/lib/plastic.rb", "the root is /work."].map { |text| text.match?(whole_path("/work")) }
  end

  def test_a_directory_does_not_match_inside_a_longer_name
    assert_equal [false, false], ["commands/worktree/closed.rb", "/work.rb"].map { |text| text.match?(whole_path("/work")) }
  end

  def test_the_build_holds_a_page_per_command_and_the_index
    paths = CommandReferenceHelper.files.keys

    assert_equal Plastic::CLI::TABLE.size, paths.grep(%r{\Adocs/reference/commands/[^/]+/README\.md\z}).size
    assert_includes paths, "docs/reference/commands/README.md"
  end

  def test_every_command_page_holds_the_new_parts_and_none_of_the_old_sections
    CommandReferenceHelper.files.select { |path, _| path.match?(%r{\Adocs/reference/commands/[^/]+/README\.md\z}) }.each do |path, body|
      assert_includes body, "## The events of one call, step by step", path
      assert_includes body, "## What one call changes", path
      ["## Components", "## What one call reads, writes and prints", "## How a call ends", "## What the page leaves out"].each { |old| refute_includes body, old, path }
    end
  end

  def test_the_index_describes_the_six_parts
    assert_includes CommandReferenceHelper.files.fetch("docs/reference/commands/README.md"), "six parts"
  end

  def test_every_built_path_is_under_the_commands_folder
    assert(CommandReferenceHelper.files.keys.all? { |path| path.start_with?("docs/reference/commands/") })
  end

  def test_every_markdown_image_is_a_built_file
    CommandReferenceHelper.files.select { |path, _| path.end_with?(".md") }.each do |path, body|
      body.scan(/\]\(([\w.-]+\.svg)\)/).flatten.each { |image| assert CommandReferenceHelper.files.key?(File.join(File.dirname(path), image)), "#{path}: #{image}" }
    end
  end

  def test_stale_reports_an_edited_text_a_missing_file_and_an_extra_file_but_not_an_equal_one
    built = { "a.md" => "one", "b.md" => "two", "c.md" => "three" }
    disk = { "a.md" => "one", "b.md" => "edited", "d.md" => "left over" }

    assert_equal %w[b.md c.md d.md], CommandReference::Build.stale(built, disk)
    assert_empty CommandReference::Build.stale(built, built)
  end
end

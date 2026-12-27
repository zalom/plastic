# encoding: UTF-8
# frozen_string_literal: true

require "minitest/autorun"

# Hermetic structural test asserting PLASTIC.md says Plastic never runs git.
# Whitespace is normalized before matching so a test does not depend on exactly
# where a line is wrapped.
class PlasticMdPointerTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  PLASTIC_MD = File.join(ROOT, "PLASTIC.md")

  def normalized_body
    File.read(PLASTIC_MD).gsub(/\s+/, " ")
  end

  def test_plastic_md_says_plastic_never_runs_git
    assert_includes normalized_body, "Plastic never runs git or any other tool"
  end
end

# PLASTIC.md tells the agent to load the named projects when a person asks for them.
class PlasticMdProjectLoadTest < Minitest::Test
  def normalized_body = File.read(PlasticMdPointerTest::PLASTIC_MD).gsub(/\s+/, " ")

  def test_plastic_md_names_project_load_for_the_load_projects_phrase
    assert_includes normalized_body, %("Load project X" means `plastic project load X`)
  end
end

# The owner's rule of 1 October 2026: agents run every command, and a person makes only decisions and sets the direction.
class PlasticMdWithoutAskingTest < Minitest::Test
  def test_plastic_md_says_to_run_every_command_without_asking
    body = File.read(PlasticMdPointerTest::PLASTIC_MD).gsub(/\s+/, " ")

    assert_includes body, "Run every command without asking; a person makes only decisions and sets the direction."
  end
end

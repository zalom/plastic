# frozen_string_literal: true

require "minitest/autorun"
require "yaml"

# The owner's release flow of 4, 5 and 11 December 2026: main is the trunk and the stable line and
# takes the bug fixes and small features, alpha holds experimental work while it is developed, beta
# holds alpha work that passed development, and main reaches alpha and beta by a direct merge with
# no pull request.
class ReleaseFlowGuardTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  RELEASE_BRANCHES = %w[alpha beta main].freeze
  RULE_PAGES = ["AGENTS.md", "CONTRIBUTING.md", "README.md", *Dir["docs/*.md", "docs/contributing/*.md", "docs/usage/*.md", base: ROOT]].freeze
  LIGHT_TRUNK = /light trunk|one trunk|frozen until|stays frozen|Frozen while|until the shaping ends|snapshot of `alpha`|ships behind a config switch/i
  OLD_FLOW = /pre-release of `main`|`beta` holds the line being tested|takes `beta` when the owner|Make each merge by its own pull request|Merge `main` into `(?:alpha|beta)` by its own pull request|verify-change origin\/alpha/

  def read(path) = File.read(File.join(ROOT, path))

  def triggers
    workflow = YAML.safe_load(read(".github/workflows/test.yml"))
    workflow.fetch(true) { workflow.fetch("on") }
  end

  def test_the_test_workflow_runs_on_a_push_to_each_release_branch
    assert_equal [], RELEASE_BRANCHES - triggers.fetch("push").fetch("branches")
  end

  def test_the_test_workflow_runs_on_a_pull_request_to_each_release_branch
    assert_equal [], RELEASE_BRANCHES - triggers.fetch("pull_request").fetch("branches")
  end

  def test_no_rule_page_names_the_light_trunk_the_freeze_or_the_switch_rule
    named = RULE_PAGES.to_h { |path| [path, read(path).scan(LIGHT_TRUNK)] }.reject { |_, words| words.empty? }

    assert_equal({}, named)
  end

  def test_the_rule_pages_are_found
    assert_equal [], ["AGENTS.md", "docs/release-lines.md", "docs/contributing/CODING_PRACTICES.md", "docs/contributing/MIGRATIONS.md"] - RULE_PAGES
  end

  def test_the_old_flow_detector_catches_a_back_merge_by_pull_request_and_leaves_a_direct_merge
    assert_equal [true, true, false], ["Merge `main` into `alpha` by its own pull request.", "`beta` is a pre-release of `main`.",
      "Merge `main` into `alpha` directly, with no pull request."].map { |text| text.match?(OLD_FLOW) }
  end

  def test_no_rule_page_holds_the_flow_before_the_owners_rulings_of_december
    named = RULE_PAGES.to_h { |path| [path, read(path).scan(OLD_FLOW)] }.reject { |_, words| words.empty? }

    assert_equal({}, named)
  end

  def test_the_release_lines_page_merges_main_into_alpha_and_beta_directly_and_keeps_each_version
    page = read("docs/release-lines.md")

    assert_equal [], ["## Merge main into alpha and beta", "git merge --no-ff --no-commit origin/main", "with no pull request",
      "ruby bin/release-check --branch", "## Move tested work from alpha to beta"].reject { |words| page.include?(words) }
  end

  def test_agents_md_sends_bug_fixes_to_main_and_merges_main_back_with_no_pull_request
    rules = read("AGENTS.md")

    assert_equal [], ["Bug fixes and small features go to `main`", "with no pull request"].reject { |words| rules.include?(words) }
  end

  # The owner's rulings of 12 December 2026: the agent that merged fixes into main cuts the patch release,
  # a minor or major release stays on the owner's word, and the shared checkout stays on main.
  CUT_RULES = ["the agent that merged them cuts the patch release", "A minor or major release stays on the owner's word",
    "The shared checkout of the repository stays on `main`"].freeze

  def test_the_release_lines_page_and_agents_md_say_who_cuts_a_release_and_where_the_shared_checkout_stays
    missing = ["docs/release-lines.md", "AGENTS.md"].to_h { |path| [path, CUT_RULES.reject { |words| read(path).gsub(/\s+/, " ").include?(words) }] }

    assert_equal({ "docs/release-lines.md" => [], "AGENTS.md" => [] }, missing)
  end

  def test_no_rule_page_cuts_every_release_on_the_owners_word
    named = RULE_PAGES.select { |path| read(path).include?("A release is cut on the owner's word") }

    assert_equal [], named
  end

  def test_the_release_lines_page_names_the_clean_install_and_the_update_from_the_previous_release
    page = read("docs/release-lines.md")

    assert_includes page, "## Prove a release before the push"
    assert_includes page, "ruby bin/build-release"
    assert_includes page, "share/active/scripts/install-release"
  end
end

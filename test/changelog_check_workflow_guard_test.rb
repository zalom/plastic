# frozen_string_literal: true

require "minitest/autorun"
require "yaml"

# The test workflow runs the changelog check on every pull request against its base branch, and
# never on a push, so a push to main, alpha or beta and the publish workflow's call never fail on it.
class ChangelogCheckWorkflowGuardTest < Minitest::Test
  WORKFLOW = File.expand_path("../.github/workflows/test.yml", __dir__)
  COMMAND = 'ruby bin/changelog-check "origin/$GITHUB_BASE_REF"'
  ON_PULL_REQUEST = "github.event_name == 'pull_request'"

  # The steps of every job that run the changelog check, each with what is wrong with it.
  def self.problems(text)
    steps = YAML.safe_load(text).fetch("jobs").values.flat_map { |job| job.fetch("steps", []) }
    checks = steps.select { |step| step.fetch("run", "").include?("bin/changelog-check") }
    return ["no step runs bin/changelog-check"] if checks.empty?

    checks.flat_map { |step| step_problems(step) }
  end

  def self.step_problems(step)
    problems = []
    problems << "the step runs #{step["run"].strip}, not #{COMMAND}" unless step["run"].strip == COMMAND
    problems << "the step runs when #{step["if"].inspect}, not only on a pull request" unless step["if"] == ON_PULL_REQUEST
    problems
  end

  def sample(condition) = <<~YAML
    jobs:
      test:
        steps:
          - name: Check the changelog
            #{condition}
            run: #{COMMAND}
  YAML

  def test_the_workflow_is_read
    assert_operator File.read(WORKFLOW).size, :>, 0
  end

  def test_the_detector_leaves_a_step_that_runs_only_on_a_pull_request
    assert_empty self.class.problems(sample("if: #{ON_PULL_REQUEST}"))
  end

  def test_the_detector_catches_a_step_that_also_runs_on_a_push
    assert_equal ["the step runs when nil, not only on a pull request"], self.class.problems(sample(""))
  end

  def test_the_detector_catches_a_workflow_with_no_check
    assert_equal ["no step runs bin/changelog-check"], self.class.problems("jobs:\n  test:\n    steps:\n      - run: ruby bin/test\n")
  end

  def test_the_test_workflow_runs_the_check_on_each_pull_request_against_its_base
    assert_empty self.class.problems(File.read(WORKFLOW))
  end
end

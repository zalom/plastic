# frozen_string_literal: true

require_relative "test_helper"
require "plastic/code_workflow"

# A refusal is the agent's step unless it carries the owner mark, owner: true. A refusal whose words name the owner,
# or a person's approval, is the owner's step: without the mark, the agent reads the agent line under it and goes on.
class RefusalOwnerGuardTest < Minitest::Test
  LIB = File.expand_path("../lib/plastic", __dir__)
  OWNER_WORDS = /\bowner\b|person's approval/i
  RAISED = /raise Refused\b.*\bowner\b/

  # Every file under lib/plastic/workflows, so a workflow that inherits another is read too, and any other file of
  # lib/plastic that declares a workflow.
  def self.workflow_files
    declared = Dir.glob(File.join(LIB, "**", "*.rb")).select { |path| File.read(path, encoding: "UTF-8").include?("< CodeWorkflow") }
    (Dir.glob(File.join(LIB, "workflows", "**", "*.rb")) | declared).sort
  end

  def self.gates
    workflow_files.each { |path| require path }
    flows = ObjectSpace.each_object(Class).select { |flow| flow < Plastic::CodeWorkflow && shipped?(flow) }
    flows.flat_map { |flow| flow.steps.grep(Plastic::CodeWorkflow::Gate).map { |gate| [flow.name, gate] } }
  end

  # A workflow of lib/plastic, not one that a test defines.
  def self.shipped?(flow) = flow.name && Object.const_source_location(flow.name)&.first.to_s.start_with?(LIB)

  def unmarked(gates) = gates.select { |_flow, gate| gate.stops == :refusal && !gate.owner && [gate.reason, gate.words, gate.because].join(" ").match?(OWNER_WORDS) }

  def unmarked_raises(text) = text.lines.grep(RAISED).grep_v(/owner: true/)

  def gate(reason, owner: nil) = Plastic::CodeWorkflow::Gate.new(reason:, stops: :refusal, pass: nil, offers: nil, because: nil, owner:)

  def test_the_workflow_files_are_read_from_the_disk
    refute_empty self.class.workflow_files
  end

  def test_the_gates_of_the_workflows_are_found
    refute_empty self.class.gates
  end

  # Node done inherits its gates from MoveNode, and the sync down preview from the sync up preview: their files hold
  # no "< CodeWorkflow", and a run of this test alone must still read their gates.
  def test_the_gates_of_a_workflow_that_inherits_another_are_found
    flows = self.class.gates.map(&:first)

    assert_equal [true, true], %w[Node::Done Sync::Down::Preview].map { |name| flows.include?("Plastic::Workflows::Code::#{name}") }
  end

  def test_the_detector_catches_a_refusal_that_names_the_owner_without_the_mark
    refute_empty unmarked([["Sample", gate("the owner decides")]])
  end

  def test_the_detector_leaves_a_refusal_that_names_the_owner_with_the_mark
    assert_empty unmarked([["Sample", gate("the owner decides", owner: true)]])
  end

  def test_the_detector_leaves_a_refusal_that_names_no_owner
    assert_empty unmarked([["Sample", gate("node %{id} is open")]])
  end

  def test_the_detector_catches_a_raised_refusal_that_names_the_owner_without_the_mark
    assert_equal 1, unmarked_raises(%(raise Refused, "the owner decides"\nraise Refused.new("the owner decides", owner: true)\n)).size
  end

  def test_every_refusal_gate_that_names_the_owner_carries_the_owner_mark
    hits = unmarked(self.class.gates).map { |flow, gate| "#{flow}: #{gate.reason}" }

    assert_empty hits
  end

  def test_every_refusal_raised_in_code_that_names_the_owner_carries_the_owner_mark
    hits = Dir.glob(File.join(LIB, "**", "*.rb")).flat_map { |path| unmarked_raises(File.read(path, encoding: "UTF-8")).map { |line| "#{path.delete_prefix("#{LIB}/")}: #{line.strip}" } }

    assert_empty hits
  end
end

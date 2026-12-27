# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "package_fixture"
require "plastic/installations/role_files"
require "plastic/installations/codex_agents"

# Done criteria c3 and c4 of intent 546: the role files carry Plastic's own delivery rules, so no job brief has to.
# Every agent that works in a worktree uses absolute paths and never switches the session's worktree. The driver
# starts a separate judge, closes each judge or helper once its result is recorded, and writes no brief of its own.
# Every harness copy installed from the role files says so.
class DeliveryRulesRoleTest < Plastic::TestCase
  include PackageFixture

  ROOT = PackageFixture::REAL_PACKAGE
  WORKTREE = ["through absolute paths", "never switch the session's worktree"].freeze
  RULES = {
    "plastic-executor" => [*WORKTREE, "no agent judges its own work"],
    "plastic-planner" => WORKTREE,
    "plastic-retriever" => WORKTREE,
    "plastic-driver" => [*WORKTREE, "no agent judges its own work", "start a separate judge agent that ran no node of the intent",
      "close each judge or helper as soon as its result is recorded and nothing waits on it", "write no brief of your own",
      "`plastic intent brief ID`"]
  }.freeze

  def flat(text) = text.gsub(/\s+/, " ").downcase

  def missing(read) = RULES.to_h { |name, rules| [name, rules.reject { |rule| flat(read.call(name)).include?(rule.downcase) }] }

  def nothing_missing = RULES.keys.to_h { |name| [name, []] }

  def test_each_role_file_carries_its_delivery_rules
    assert_equal nothing_missing, missing(->(name) { File.read(File.join(ROOT, "agents", "#{name}.md")) })
  end

  def test_the_copies_installed_for_claude_code_and_hermes_carry_them
    Plastic::Installations::RoleFiles.new(ROOT).call(File.join(@home, "agents"))

    assert_equal nothing_missing, missing(->(name) { File.read(File.join(@home, "agents", "#{name}.md")) })
  end

  def test_the_copies_installed_for_codex_carry_them
    Plastic::Installations::CodexAgents.new(ROOT).call(File.join(@home, "codex"))

    assert_equal nothing_missing, missing(->(name) { File.read(File.join(@home, "codex", "#{name}.toml")).gsub("\\n", "\n") })
  end
end

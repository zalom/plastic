if ENV["COVERAGE"]
  require "simplecov"
  SimpleCov.start do
    enable_coverage :branch
    skip "/test/"
    cover "{lib,scripts,bin,tools}/**/*.rb"
  end
end

require "minitest/autorun"
require "fileutils"
require "tmpdir"
$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
$LOAD_PATH.unshift File.expand_path("../scripts/lib", __dir__)
$LOAD_PATH.unshift File.expand_path("../tools", __dir__)

module Plastic
  # The base class of every kernel test. Each test gets its own copy of a
  # home built once per process, the way Rails loads the schema once and
  # rolls each test back. A class picks a named home from test/fixtures/homes
  # with `fixtures`.
  #
  # The live command line's tests share this file, and its constants clash
  # with the kernel's. So the kernel and the helpers load when the first
  # kernel test class inherits from this one, not when the file loads.
  class TestCase < Minitest::Test
    HELPERS = File.expand_path("test_helpers", __dir__)
    STAMP = "2026-10-05T10:00:00+02:00"
    # The line under a refusal whose step the owner decides.
    OWNER_LINE = "This step belongs to the owner. Stop and ask; do not retry with a flag.\n"

    def self.inherited(subclass)
      super
      TestCase.boot
    end

    def self.boot
      return if @booted

      @booted = true
      require "plastic/cli"
      require "plastic/graph"
      SQLite3::ForkSafety.suppress_warnings!
      require File.expand_path("fixtures/routines", __dir__)
      Dir[File.join(HELPERS, "*.rb")].each { |helper| require helper }
      include StoreHelper, CommandHelper, WorkflowHelper, DatabaseHelper, CallAssertions, PreviewHelper, CaseHelper, TimeZone
    end

    def self.fixtures(name = nil)
      @fixtures = name if name
      @fixtures || (superclass.respond_to?(:fixtures) ? superclass.fixtures : :empty)
    end

    def setup
      @template = Homes.template(self.class.fixtures)
      @home = @template.dir
      @plastic_home = File.join(@home, ".plastic")
      @template.begin
      mark_stores_recently_backed_up
    end

    # The home sits inside the test's own transaction, which VACUUM INTO cannot copy, so an automatic backup there would only fail. A folder named for the current minute keeps it from being due.
    def mark_stores_recently_backed_up
      stamp = Plastic::Graph::Backup::FolderName.timestamp(Time.now)
      Dir.glob(File.join(@plastic_home, "stores", "*")).each { |root| FileUtils.mkdir_p(File.join(root, "backups", stamp)) }
    end

    def teardown
      @template.reset
    end
  end
end

# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/graph/disposable_copy"

# DisposableCopy#copied reads a path into the original home as the same path in the copy, and #original reads it back
# as the caller gave it.
class DisposableCopyPathsTest < Plastic::TestCase
  def within_copy
    with_home do |home|
      Plastic::Graph::DisposableCopy.new(home, "global").within { |copy| yield home, copy }
    end
  end

  def test_a_path_into_the_home_as_named_is_read_in_the_copy
    within_copy { |home, copy| assert_equal "#{copy.path}/stores/global/x", copy.copied("#{home}/stores/global/x") }
  end

  def test_a_path_into_the_home_with_its_links_resolved_is_read_in_the_copy
    within_copy { |home, copy| assert_equal "#{copy.path}/stores/global/x", copy.copied("#{File.realpath(home)}/stores/global/x") }
  end

  def test_a_path_outside_the_home_stays_as_given
    within_copy do |home, copy|
      assert_equal ["stores/global/x", "#{home}-other/x"], [copy.copied("stores/global/x"), copy.copied("#{home}-other/x")]
    end
  end

  def test_a_copied_path_reads_back_as_the_caller_gave_it
    within_copy do |home, copy|
      given = "#{File.realpath(home)}/stores/global//x"

      assert_equal "#{given} is refused", copy.original("#{copy.copied(given)} is refused")
    end
  end
end

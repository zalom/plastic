# frozen_string_literal: true

require_relative "../test_helper"
require_relative "../support/child_process"
require "json"

# The status line hook prints one line from the harness payload and, when the payload carries
# a quota meter, writes the quota cache that a watcher reads. Each case runs the hook with bash
# in a throwaway home and reads the cache back.
class StatuslineTest < Minitest::Test
  HOOK = File.expand_path("../../hooks/statusline", __dir__)
  BASH = File.exist?("/bin/bash") ? "/bin/bash" : "bash"
  FIVE_HOUR = { "used_percentage" => 42.5, "resets_at" => 1_797_076_800 }.freeze
  SEVEN_DAY = { "used_percentage" => 14, "resets_at" => 1_797_500_000 }.freeze
  PAYLOAD = {
    "session_id" => "3f2a9c1e-session", "model" => { "display_name" => "Opus" },
    "workspace" => { "current_dir" => "/tmp/project" }, "cost" => { "total_cost_usd" => 1.234 },
    "context_window" => { "used_percentage" => 12, "context_window_size" => 200_000 },
    "rate_limits" => { "five_hour" => FIVE_HOUR, "seven_day" => SEVEN_DAY }
  }.freeze

  def setup
    @home = Dir.mktmpdir("statusline-home")
  end

  def teardown
    FileUtils.rm_rf(@home)
  end

  def render(payload)
    out, err, status = ChildProcess.capture3({ "HOME" => @home }, BASH, HOOK, stdin_data: JSON.generate(payload))
    [out.gsub(/\e\[[0-9;]*m/, ""), err, status.exitstatus]
  end

  def cache_folder = File.join(@home, ".plastic", ".cache")

  def cache_path = File.join(cache_folder, "rate-limits.json")

  def cache
    JSON.parse(File.read(cache_path))
  end

  def with_limits(limits) = PAYLOAD.merge("rate_limits" => limits)

  def test_a_full_reading_names_the_session_and_the_harness_and_keeps_both_reset_times
    render(PAYLOAD)

    assert_equal({ "five_hour" => 42, "seven_day" => 14, "resets_at" => "1797076800", "seven_day_resets_at" => "1797500000",
                   "session" => "3f2a9c1e-session", "harness" => "claude-code" }, cache.except("at"))
  end

  def test_the_reading_carries_the_time_it_was_written_in_utc
    render(PAYLOAD)

    assert_match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/, cache.fetch("at"))
  end

  def test_a_missing_five_hour_meter_is_still_written_with_null_for_the_meter_and_its_reset
    render(with_limits("seven_day" => SEVEN_DAY))

    assert_equal [nil, nil, 14, "1797500000"], cache.values_at("five_hour", "resets_at", "seven_day", "seven_day_resets_at")
  end

  def test_a_missing_weekly_reset_is_written_as_null
    render(with_limits("five_hour" => FIVE_HOUR, "seven_day" => { "used_percentage" => 95 }))

    assert_equal({ "seven_day" => 95, "seven_day_resets_at" => nil }, cache.slice("seven_day", "seven_day_resets_at"))
  end

  def test_a_payload_with_no_session_id_writes_a_null_session_and_still_names_the_harness
    render(PAYLOAD.except("session_id"))

    assert_equal({ "session" => nil, "harness" => "claude-code" }, cache.slice("session", "harness"))
  end

  def test_a_payload_with_no_meter_leaves_an_earlier_reading_untouched
    FileUtils.mkdir_p(cache_folder)
    File.write(cache_path, "earlier\n")
    render(PAYLOAD.except("rate_limits"))

    assert_equal "earlier\n", File.read(cache_path)
  end

  def test_the_reading_replaces_the_cache_in_one_move_and_leaves_no_temporary_file
    render(PAYLOAD)

    assert_equal ["rate-limits.json"], Dir.children(cache_folder)
  end

  def test_the_printed_status_line_names_the_model_the_context_both_meters_the_cost_and_the_path
    out, err, exit_code = render(PAYLOAD)

    assert_equal ["Opus · ctx 12% (24k/200k) · 5h 42% · 7d 14% · $1.23 · /tmp/project\n", "", 0], [out, err, exit_code]
  end

  def write_home(version, config)
    FileUtils.mkdir_p(File.join(@home, ".plastic"))
    File.write(File.join(@home, ".plastic", "VERSION"), "#{version}\n")
    File.write(File.join(@home, ".plastic", "config.yml"), config)
  end

  def test_a_paused_home_appends_paused_to_the_plastic_version
    write_home("3.1.0", "---\nversion: 3\nglobal:\n  paused: true\n")

    assert_includes render(PAYLOAD).first, "Plastic 3.1.0 (paused) · /tmp/project"
  end

  def test_a_home_that_is_not_paused_shows_the_version_alone
    write_home("3.1.0", "---\nversion: 3\nglobal:\n  paused: false\nclaude-code:\n  paused: true\n")

    assert_includes render(PAYLOAD).first, "Plastic 3.1.0 · /tmp/project"
  end
end

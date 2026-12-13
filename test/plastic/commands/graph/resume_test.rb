# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../../lib/plastic/commands/graph/resume"
require_relative "../../../../lib/plastic/commands/next"
require_relative "../../../../lib/plastic/commands/intent/auto"
require_relative "../../../../lib/plastic/commands/node/add"
require_relative "../../../../lib/plastic/commands/node/claim"
require_relative "../../../../lib/plastic/commands/node/done"
require_relative "../../../../lib/plastic/commands/node/fail"
require_relative "../../../../lib/plastic/commands/node/ask"
require_relative "../../../../lib/plastic/commands/store/sync/up"

# Calls and fixtures the graph resume tests share.
module GraphResumeHelper
  CLEAR_SPEC = "# Spec\n\n## Done criteria\n- [done] ships\n\n## Open Questions\n- none\n"

  def call(*args) = plastic("graph", "resume", *args, table: Plastic::CLI::TABLE)

  def lines(result) = result.out.lines(chomp: true).map { |line| line.squeeze(" ") }

  def next_line(result) = lines(result).find { |line| line.start_with?("next:") }

  def register(*slugs)
    entries = slugs.map { |slug| "  #{slug}:\n    path: #{Dir.mktmpdir}\n" }.join
    File.write(File.join(@plastic_home, "projects.yml"), "projects:\n#{entries}")
  end

  def store_folder(slug) = Plastic::Graph::Knowledge::StoreFolder.new(File.join(@plastic_home, "stores", slug))

  def store_intent(slug, title)
    work = Plastic::Graph.create(home: @plastic_home, store: slug).work
    intent = work.write_intent(title:)
    work.print_intent(intent.intent_id)
    intent
  end

  def clear_spec(slug, intent)
    store_folder(slug).write("#{intent.dir}/spec.md", CLEAR_SPEC)
    plastic("store", "sync", "up", "--project", slug, table: Plastic::CLI::TABLE)
    plastic("intent", "approve", intent.intent_id, "--project", slug, table: Plastic::CLI::TABLE)
  end

  def ready_intent(title = "Alpha")
    intent = open_intent(title)
    write("#{intent.dir}/spec.md", CLEAR_SPEC)
    plastic("store", "sync", "up", table: Plastic::CLI::TABLE)
    plastic("intent", "approve", intent.intent_id, table: Plastic::CLI::TABLE)
    plastic("intent", "start", intent.intent_id, env: { "PLASTIC_SESSION" => "s-1" }, table: Plastic::CLI::TABLE)
    intent
  end

  def add_node(intent, title) = plastic("node", "add", intent.intent_id, title, "--criterion", "done", table: Plastic::CLI::TABLE)

  def node(verb, intent, node_id, *rest) = plastic("node", verb, intent.intent_id, node_id, *rest, table: Plastic::CLI::TABLE, env: { "PLASTIC_SESSION" => "s-1" })

  def intent_with_nodes_in_each_state
    intent = ready_intent
    %w[a b c d].each { |title| add_node(intent, title) }
    %w[n1 n2 n3 n4].each { |node_id| node("claim", intent, node_id, "--agent", "tester") }
    node("done", intent, "n1", "ok")
    node("fail", intent, "n3", "broke")
    node("ask", intent, "n4", "which way")
    intent
  end

  def copy_intent_files(from, to)
    source = store_folder(from)
    target = store_folder(to)
    Dir.glob("store/**/*", base: source.root).select { |rel| source.exist?(rel) }.each { |rel| target.write(rel, source.read(rel)) }
  end
end

class GraphResumeTest < Plastic::TestCase
  include GraphResumeHelper

  def test_one_store_names_the_intent_in_play
    intent_with_nodes_in_each_state

    result = call

    assert_equal [0, ""], [result.code, result.err]
    assert_includes lines(result), "store: global"
    assert_includes lines(result), "in play: 1 Alpha (in_progress)"
  end

  def test_a_done_node_prints_as_a_done_line
    intent_with_nodes_in_each_state

    assert_includes lines(call), "done: n1 a"
  end

  def test_claimed_failed_and_needs_info_nodes_print_as_in_progress_lines
    intent_with_nodes_in_each_state

    assert_includes lines(call), "in progress: n2 claimed b"
    assert_includes lines(call), "in progress: n3 failed c"
    assert_includes lines(call), "in progress: n4 needs_info d"
  end

  def test_a_done_node_is_not_listed_as_in_progress
    intent_with_nodes_in_each_state

    refute_includes lines(call), "in progress: n1 done a"
  end

  def test_the_last_log_lines_of_the_intent_in_play_print
    intent_with_nodes_in_each_state

    assert_equal 5, lines(call).count { |line| line.start_with?("log: - ") }
  end

  def test_the_log_lines_show_their_time_in_the_zone_of_the_machine
    intent_with_nodes_in_each_state
    times = lines(call).grep(/\Alog: - /).map { |line| line.split[2] }

    assert_equal [5, []], [times.size, times.grep(/Z\z/)]
  end

  def test_no_more_than_five_savepoint_lines_print
    intent_with_nodes_in_each_state

    assert_operator lines(call).count { |line| line.start_with?("savepoint:") }, :<=, 5
  end

  def test_a_ready_node_gives_the_claim_command_plastic_next_gives
    intent = ready_intent
    add_node(intent, "a")

    assert_equal "next: plastic node claim 1 n1 --agent NAME", next_line(call)
    assert_equal next_line(plastic("next", table: Plastic::CLI::TABLE)), next_line(call)
  end

  def test_an_intent_with_no_nodes_hands_planning_to_the_agent
    ready_intent

    result = call

    assert_includes lines(result).find { |line| line.start_with?("then: ") }, "Read the intent's goal and done criteria. Add work with plastic node add 1 TITLE --criterion KEY, " \
      "then add dependencies with plastic edge add. An edge FROM TO means TO reads, changes or tests what FROM makes. " \
      "Nodes with no path between them may run at the same time. A red test node comes before the code it tests. " \
      "Run plastic graph check 1 after the edges and repair each finding it names, then use plastic graph ready 1."
    refute_includes result.out, "then: (because"
  end

  def test_an_intent_with_no_nodes_and_no_repository_is_not_told_to_map_the_code
    ready_intent

    refute_includes lines(call).find { |line| line.start_with?("then: ") }, "architecture mapping tool"
  end

  def test_an_intent_with_no_nodes_in_a_project_with_a_repository_is_told_to_map_the_code_and_read_agents_md_before_planning
    register("b")
    intent = store_intent("b", "Beta")
    clear_spec("b", intent)
    plastic("intent", "start", intent.intent_id, "--project", "b", env: { "PLASTIC_SESSION" => "s-1" }, table: Plastic::CLI::TABLE)

    then_line = lines(call("--stores", "b")).find { |line| line.start_with?("then: ") }

    assert_includes then_line, "Before you plan, map the code with an architecture mapping tool such as Enola, and read the project's AGENTS.md, " \
      "so you plan the graph from the real architecture; Plastic runs no tool. Read the intent's goal"
  end

  def test_several_open_intents_and_no_lock_pick_none
    open_intent("Alpha")
    open_intent("Beta")

    result = call

    assert_includes lines(result), "in play: none alone"
    assert_includes lines(result), "open: 1 Alpha (open)"
    assert_includes lines(result), "open: 2 Beta (open)"
  end

  def test_json_carries_every_open_intent_not_the_last_one
    open_intent("Alpha")
    open_intent("Beta")

    result = JSON.parse(call("--json").out).fetch("result")

    assert_equal ["1 Alpha (open)", "2 Beta (open)"], result.fetch("open").map { |heading| heading.squeeze(" ") }
  end

  def test_a_store_with_nothing_open_has_no_intent_in_play
    result = call

    wanted = ["store: global", "in play: none", "then: nothing is open", "next: plastic status"]

    assert_equal [0, "", wanted], [result.code, result.err, lines(result) & wanted]
  end

  def test_a_ready_node_prints_the_log_the_then_line_and_the_claim_as_next
    intent = ready_intent
    add_node(intent, "a")

    result = call

    wanted = ["in play: 1 Alpha (in_progress)", "then: plastic node claim 1 n1 --agent NAME (because node n1 is ready)", "next: plastic node claim 1 n1 --agent NAME"]

    assert_equal [0, "", wanted, 4], [result.code, result.err, lines(result) & wanted, lines(result).count { |line| line.start_with?("log: ") }]
  end

  def test_no_store_with_work_sends_the_agent_to_plastic_status
    assert_equal "next: plastic status", next_line(call)
  end

  def test_a_resume_changes_no_database_and_no_file
    intent_with_nodes_in_each_state
    before = snapshot(store_root)

    call

    assert_equal before, snapshot(store_root)
  end
end

class GraphResumeStoresTest < Plastic::TestCase
  include GraphResumeHelper

  def test_two_stores_print_in_the_order_named
    register("b")
    store_intent("b", "Beta")
    open_intent("Alpha")

    result = call("--stores", "b,global")

    assert_equal %w[store:\ b store:\ global], lines(result).grep(/\Astore:/)
  end

  def test_the_next_line_names_the_first_store_with_work
    register("b")
    clear_spec("b", store_intent("b", "Beta"))
    open_intent("Alpha")

    result = call("--stores", "b,global")

    assert_equal "next: plastic intent start 1 --project b", next_line(result)
    assert_includes lines(result).find { |line| line.start_with?("because:") }, "store b"
  end

  def test_the_next_line_skips_a_store_with_nothing_open
    register("b")
    clear_spec("b", store_intent("b", "Beta"))

    result = call("--stores", "global,b")

    assert_equal "next: plastic intent start 1 --project b", next_line(result)
  end

  def test_each_then_line_holds_a_stores_own_next_command
    register("b")
    clear_spec("b", store_intent("b", "Beta"))

    result = call("--stores", "global,b")

    assert_equal [0, "", ["store: global", "store: b"]], [result.code, result.err, lines(result).grep(/\Astore: /)]
    assert_equal ["then: nothing is open", "in play: 1 Beta (open)", "then: plastic intent start 1 (because intent 1 is open)", "next: plastic intent start 1 --project b"],
      lines(result).grep(/\A(in play|then|next): /).reject { |line| line == "in play: none" }
  end

  def test_a_store_whose_intent_has_no_done_criteria_names_the_spec_command_as_its_then_line
    register("b")
    store_intent("b", "Alpha")

    result = call("--stores", "global,b")
    shown = lines(result).map { |line| line.sub(/\A(log: - )\S+/) { "#{$1}TIME" } }

    assert_equal [0, ""], [result.code, result.err]
    assert_equal ["store: global", "in play: none", "then: nothing is open", "store: b", "in play: 1 Alpha (open)", "log: - TIME - - - opened - - Opened: Alpha",
      "then: plastic intent spec 1 (because intent 1 has no done criteria)", "", "next: plastic intent spec 1 --project b"], shown.reject { |line| line.start_with?("because:") }
  end

  def test_a_future_intent_whose_spec_is_settled_names_its_start_as_its_then_line
    intent = open_intent(status: "future")
    write("#{intent.dir}/spec.md", CLEAR_SPEC)
    plastic("store", "sync", "up", table: Plastic::CLI::TABLE)

    result = call

    assert_equal [0, ""], [result.code, result.err]
    assert_includes lines(result), "then: plastic intent start 1 (because intent 1 is future; its Why phase begins with plastic intent start 1, " \
                                   "or with plastic intent auto 1 for agent delivery)"
    assert_equal "next: plastic intent start 1", next_line(result)
  end

  def test_a_name_that_is_no_project_exits_2_and_lists_the_projects
    register("b")

    result = call("--stores", "nope")

    assert_equal [2, ""], [result.code, result.out]
    assert_includes result.err, "no registered project named \"nope\"; the projects are b"
  end

  def test_stores_naming_no_store_exits_2
    result = call("--stores", ",")

    assert_equal [2, ""], [result.code, result.out]
    assert_includes result.err, "name at least one store"
  end

  def test_stores_with_project_exits_2
    register("b")

    result = call("--stores", "b", "--project", "b")

    assert_equal [2, ""], [result.code, result.out]
    assert_includes result.err, "--stores"
  end

  def test_a_store_named_twice_prints_once
    register("b")
    store_intent("b", "Beta")

    result = call("--stores", "b,b")

    assert_equal ["store: b"], lines(result).grep(/\Astore:/)
  end
end

class GraphResumeRebuildTest < Plastic::TestCase
  include GraphResumeHelper

  def test_rows_missing_and_files_present_say_how_many_intent_folders_the_files_hold
    register("c")
    FileUtils.mkdir_p(File.join(@plastic_home, "stores", "c", "store", "1--first"))
    FileUtils.mkdir_p(File.join(@plastic_home, "stores", "c", "store", "2--second"))

    result = call("--stores", "c")

    assert_equal 0, result.code
    assert_includes lines(result), "rows: none; the files hold 2 intent folders"
  end

  def test_rows_missing_with_no_index_name_sync_up_as_the_step
    register("c")
    FileUtils.mkdir_p(File.join(@plastic_home, "stores", "c", "store", "1--first"))

    assert_includes lines(call("--stores", "c")), "then: plastic store sync up --project c"
  end

  def test_sync_up_fails_on_an_intent_folder_with_no_intent_file_and_writes_no_row
    register("c")
    store_folder("c").write("store/1--first/spec.md", CLEAR_SPEC)

    result = plastic("store", "sync", "up", "--project", "c", table: Plastic::CLI::TABLE)

    assert_equal 1, result.code
    assert_empty Plastic::Graph.create(home: @plastic_home, store: "c").retrieval.intents
  end

  def test_sync_up_rebuilds_the_rows_of_a_folder_that_holds_its_index_with_no_flag
    register("c")
    intent = store_intent("src", "First")
    copy_intent_files("src", "c")

    result = plastic("store", "sync", "up", "--project", "c", table: Plastic::CLI::TABLE)

    assert_equal 0, result.code
    assert_equal [intent.intent_id], Plastic::Graph.create(home: @plastic_home, store: "c").retrieval.intents.map(&:intent_id)
  end

  def test_rows_missing_with_an_index_name_sync_up_as_the_step
    register("c")
    store_intent("src", "First")
    copy_intent_files("src", "c")

    assert_includes lines(call("--stores", "c")), "then: plastic store sync up --project c"
  end

  def test_a_store_with_rows_missing_offers_sync_up_as_the_next_command
    register("c")
    store_intent("src", "First")
    copy_intent_files("src", "c")

    assert_equal "next: plastic store sync up --project c", next_line(call("--stores", "c"))
  end

  def test_the_log_rows_print_the_line_of_a_write
    intent = ready_intent
    work = Plastic::Graph.open(home: @plastic_home, store: "global", session: "s-1").work
    work.add_ruling(intent_id: intent.intent_id, text: "kept")

    assert(lines(call).any? { |line| line.start_with?("log: - ") && line.include?(" ruled ") })
  end
end

class GraphResumeBlockedTest < Plastic::TestCase
  def test_a_store_whose_open_intent_waits_names_what_it_waits_on
    open_intent("Alpha")
    open_intent("Beta", status: "parked")
    store_graphs.work.add_link(from_ref: "1", to_ref: "2", kind: "needs")

    assert_includes plastic("graph", "resume", table: Plastic::CLI::TABLE).out, "nothing is ready: intent 1 waits on intent 2"
  end
end

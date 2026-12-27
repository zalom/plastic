# frozen_string_literal: true

require_relative "../cli/hook"
require_relative "../graph"
require_relative "../cli/wiring"
require_relative "../doctor"
require_relative "../workflows/installation"
require_relative "../graph/backup/due"
require_relative "../harnesses/detection"
require_relative "recap"
require_relative "doctor_line"

module Plastic
  module Hooks
    # SessionStart: names the harness, opens the session row with it, then
    # prints the Recap the rows alone carry, and, on a session that starts
    # fresh, one line naming plastic doctor when a doctor check fails or when
    # the harness it recorded is not registered.
    # Nothing here is call memory: a hook keeps no command run.
    class Start < CLI::Hook
      changes(store: "The databases of the store are kept out of its versioning", local: "The session row of the call is opened or kept", backups: "The current and the global store take a backup when the newest is older than 12 hours. With backup.daily on, every store takes its start-of-day backup on the first call of the day")

      def initialize(argv, health: method(:failing_checks), **rest)
        super(argv, **rest)
        @health = health
      end

      def respond(event)
        back_up_stores
        doctor = DoctorLine.new(scope, harness, session_id:, health: @health, err: environment.err)
        [*recap(event), doctor.line(event[:source])].compact.join("\n")
      end

      # While Plastic is paused the session start only says so, lists the commands that still run, and writes no
      # session row. The list is read from the works_when_paused marks of the command table, never written by hand.
      def paused_reply
        ["Plastic is paused.",
          "The Plastic instructions page applies only to these commands while paused:",
          *open_commands.map { |tool| "  #{tool.usage_line}" },
          "Carry on with your task without Plastic.",
          "plastic unpause turns it back on, and only the owner runs it, from a terminal."].join("\n")
      end

      private

      def open_commands = CLI::TABLE.keys.map { |name| CLI.tool(name) }.select(&:works_when_paused?)

      def failing_checks(scope, harness) = Doctor.failing(scope, harness:, running: Workflows::Installation.running(scope), now: environment.now, store: Wiring.store(scope.plastic_home, clock: environment.clock))

      def back_up_stores
        home = scope.plastic_home
        retention = Wiring.backup_retention(home)
        [scope.slug, Scope::GLOBAL].uniq.each do |slug|
          Graph::Backup::Due.new(home:, slug:, now: environment.now, retention:).call("session start")
        end
      end

      def harness
        @harness ||= Harnesses::Detection.new(event:, env: environment.env, processes: environment.processes, session_id:).harness
      end

      def recap(event)
        graphs = Wiring.graphs(home: scope.plastic_home, store: scope.slug, session: session_id, clock: environment.clock)
        open_session_row(graphs.work)
        recap_of(graphs.retrieval, event[:source]).lines(now: environment.now)
      end

      def recap_of(retrieval, source) = Recap.new(retrieval, session_id:, source:, directory:)

      # The store's databases stay out of its versioning before any read.
      def open_session_row(work)
        work.ignore_databases
        return environment.err.puts("plastic hook: the event names no session; nothing recorded") unless session_id

        work.open_session(session_id, harness:, directory:)
      end
    end
  end
end

# frozen_string_literal: true

require "forwardable"
require_relative "backup/store_backups"
require_relative "printer"
require_relative "knowledge/prints"
require_relative "knowledge/sync/preview"
require_relative "knowledge/folders/import"
require_relative "knowledge/sync/hand_edits"
require_relative "writers"
require_relative "work/logged_writes"
require_relative "work/session_intent"
require_relative "knowledge/intent/noter"

module Plastic
  module Graph
    # The write side of the graphs: command runs and sessions at the
    # home, and the rows and printed files of one store. Every write keeps
    # the store's databases out of its versioning. `session` names the
    # harness session this call runs as, nil when the harness sets none.
    class GraphWriter
      extend Forwardable

      def_delegators "@writers.sessions", :open_session, :stamp_turn, :end_session, :write_note
      def_delegator "@writers.intents", :activate, :activate_intent
      def_delegator "@writers.intents", :open_problem, :open_intent_problem
      def_delegator "@writers.intents", :problem, :intent_problem
      def_delegator "@writers.intents", :ref_line
      def_delegator "@writers.revisions", :change, :revision
      def_delegator "Plastic::Graph::Knowledge::Intent::Noter", :problem, :note_problem
      def_delegator "@logged.reporter", :problem, :report_problem
      def_delegator "@logged.reporter", :file, :report_file
      def_delegator "@logged.reporter", :state, :report_state
      def_delegator "@logged.reporter", :restate, :restate_report
      def_delegator "@logged.unreporter", :problem, :unreport_problem
      def_delegators :@logged, :close_intent, :abandon_intent, :park_intent, :approve_intent, :add_ruling, :add_verdict,
        :revise_intent, :note_intent, :write_document, :report_intent, :unreport_intent, :amend_intents, :add_node, :claim_node, :record_run, :record_cost, :done_node, :fail_node, :ask_node, :impede_node, :resolve_node, :release_node,
        :remove_node, :add_edge, :remove_edge, :drive_intent, :driver_problem, :driven?, :renew_claims, :renew_node, :release_claims, :release_driver
      def_delegators "@writers.verdicts", :rounds_left?
      def_delegator "@logged.grants", :write, :grant_round
      def_delegator "@logged.handovers", :write, :hand_over
      def_delegator "@logged.owner_closes", :write, :close_by_owner
      def_delegators "@writers.links", :add_link, :remove_link
      def_delegator "@writers.links", :target_problem, :link_target_problem
      def_delegator "@writers.links", :refusal, :link_refusal
      def_delegator "@writers.sync", :plan, :sync_plan
      def_delegator "@writers.sync", :apply, :sync_apply
      def_delegator "@writers.sync", :hand_edited
      def_delegator "@writers.sync.printer", :written, :printed
      def_delegator :@folder, :ignore_databases
      def_delegator :@folder, :database_only?

      def initialize(databases, folder:, retrieval:, session: nil, **seams)
        @folder = folder
        @retrieval = retrieval
        @writers = Writers.new(databases, retrieval, folder, session, seams.fetch(:clock, Time))
        @logged = Work::LoggedWrites.new(@writers)
      end

      # A command run is call memory, kept off the report.
      def save_command_run(command_run)
        row = command_run.to_h.merge(store: @retrieval.store, subject: command_run.subject.to_s, session_id: @writers.session)
        @writers.databases.fetch(:local).transaction { |batch| batch.put(:command_runs, row) }
        command_run
      end

      def write_intent(**intent)
        @folder.ignore_databases
        @logged.write_intent(**intent)
      end

      # Prints store/index.json and every file of one intent; returns the paths written. With sync.keep_resources_edits on,
      # a file under resources/ that changed since its last print is left as written.
      def print_intent(intent_id)
        @folder.ignore_databases
        prints = [Prints.index(@retrieval), *Prints.of_intent(@retrieval, @retrieval.intent(intent_id))]
        @writers.sync.printer.print(Knowledge::Sync::HandEdits.new(@retrieval, @folder, @writers.databases, prints).printable)
      end

      # The snapshot restores exact bytes; the work.log it holds lacks the line this call just wrote, so that one file is printed again.
      # Returns [ok, problem, kind]; kind is :failure, nil on success.
      def unarchive_intent(intent_id)
        @logged.unarchive_intent(intent_id).tap { |ok,| @writers.sync.printer.reprint(Prints.log_of(@retrieval, intent_id)) if ok }
      end

      # Takes the folders of closed intents, or the one of intent `only`, into the rows and removes them; with `dry_run`, in a disposable copy, so nothing changes.
      def import_folders(dry_run: false, only: nil)
        return Knowledge::Sync::Preview.new(home_dir, @retrieval.store, {}).on_copy(@folder.sync, &:import_folders) if dry_run

        sync = @folder.sync
        every = Knowledge::StoreFolder.new(@folder.root, sync: sync.with(selection: sync.selection.everything))
        Knowledge::Folders::Import.new(every, @retrieval, @writers.databases).call(only:)
      end

      def print_index = @writers.sync.printer.print([Prints.index(@retrieval)])

      def preview_sync(options, direction: :up)
        Knowledge::Sync::Preview.new(home_dir, @retrieval.store, options, direction:).preview(@folder.sync)
      end

      # Returns [ok, problem, kind]; kind is :failure or :refusal, nil on success.
      def archive_intent(intent_id)
        @folder.ignore_databases
        @logged.archive_intent(intent_id)
      end

      # The backups of this store: write, preview, list, purge and restore.
      def backups
        store = @retrieval.store
        Backup::StoreBackups.new(local_db, File.join(home_dir, "stores", store), @retrieval, session: @writers.session, clock: @writers.clock)
      end

      private

      def local_db = @writers.databases.fetch(:local)

      def home_dir = File.dirname(local_db.path)
    end
  end
end

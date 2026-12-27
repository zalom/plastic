# frozen_string_literal: true

module Plastic
  class TestCase
    # The graphs of the global store of the test's home, and reads of the
    # files they print.
    module StoreHelper
      def store_root = File.join(@plastic_home, "stores", "global")

      def store_path(path) = File.join(store_root, path)

      # The row store/index.json lists for an intent, nil when it lists none.
      def listed(id) = JSON.parse(File.read(store_path("store/index.json"))).fetch("intents").find { |row| row.fetch("intent_id") == id }

      def store_graphs = Plastic::Graph.open(home: @plastic_home, store: "global")

      def store_database = store_graphs.databases.fetch(:store)

      # Registers a repository for the global store in projects.yml, so its intents get a code worktree, and returns its path.
      def register_repo(path = File.join(@home, "repo"))
        File.write(File.join(@plastic_home, "projects.yml"), "projects:\n  global:\n    path: #{path}\n")
        path
      end

      # Commits the test's own writes, closes the store connection and deletes the retrieval file, as a lost file is.
      # The reset puts every database back from its pristine copy.
      def lose_retrieval_file
        path = store_database.path
        retrieval_file = store_database.retrieval_path
        Plastic::Graph::Database::ConnectionPool.connections[path].commit
        @template.restore_every_database
        Plastic::Graph::Database::ConnectionPool.connections.delete(path).close
        File.delete(retrieval_file)
      end

      def reindex = Plastic::Graph::Retrieval::Index.new(store_database, origin).rebuild

      def origin = Plastic::Graph::Origin.new(@plastic_home).id

      def folder = Plastic::Graph::Knowledge::StoreFolder.new(store_root)

      def write(path, text) = folder.write(path, text)

      def retrieval = store_graphs.retrieval

      def structure = retrieval.structure

      def archived?(intent_id) = retrieval.archives.archived?(intent_id)

      # A new open intent with its files printed, as plastic intent start leaves it.
      def open_intent(title = "Alpha", **fields)
        work = store_graphs.work
        intent = work.write_intent(title:, **fields)
        work.print_intent(intent.intent_id)
        reindex
        intent
      end

      # An intent in progress with the owner's go-ahead whose synced spec.md holds one done criterion, so a node can name its key and be claimed.
      def open_keyed_intent(title = "Alpha", key: "done", **fields)
        intent = open_intent(title, **fields)
        write("#{intent.dir}/spec.md", "# Spec\n\n## Done criteria\n- [ ] [#{key}] it is done\n")
        sync_up
        store_graphs.work.approve_intent(intent.intent_id)
        store_graphs.work.activate_intent(intent.intent_id)
        intent
      end

      # Reads every changed file of the store into its rows, as plastic store sync up does.
      def sync_up
        work = store_graphs.work
        work.sync_apply(work.sync_plan(:up, {}))
        reindex
      end

      # Writes the rows one read adds.
      def apply_read(read)
        store_database.transaction { |batch| batch.apply([read.apply]) }
      end

      # The one item of a list, asserted to be the only one.
      def sole(list)
        assert_equal 1, list.size, list.inspect
        list.first
      end

      # Every file under `dir` with its bytes, dot files included.
      def snapshot(dir)
        files = Dir.glob("**/*", File::FNM_DOTMATCH, base: dir).select { |rel| File.file?(File.join(dir, rel)) }
        files.sort.to_h { |rel| [rel, File.binread(File.join(dir, rel))] }
      end
    end
  end
end

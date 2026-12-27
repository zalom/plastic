# frozen_string_literal: true

require "digest"
require "fileutils"
require_relative "../backup/folders"
require_relative "../evidence/text"
require_relative "front_matter"
require_relative "intent"
require_relative "store_path"
require_relative "sync_settings"

module Plastic
  module Graph
    module Knowledge
      # The files of one store folder, by path relative to it. The folder holds
      # its databases, INDEX.md in a store not yet imported, store/index.json,
      # and one folder per intent under store/.
      class StoreFolder
        INDEX = "store/index.json"
        LEGACY_INDEX = "INDEX.md"
        IGNORE_FILE = ".gitignore"
        IGNORED = ["*.db", "*.db-journal", "#{Backup::Folders::NAME}/"].freeze
        # Machine state of the command line that runs today, never a record.
        SKIPPED = Layout.skipped

        attr_reader :root, :sync

        def initialize(root, sync: SyncSettings.none)
          @root = root
          @sync = sync
        end

        def path(rel) = File.join(root, rel)

        # Whether the store keeps its work in the database only, so that no file is printed.
        def database_only? = sync.database_only?

        def exist?(rel) = File.file?(path(rel))

        def read(rel) = File.binread(path(rel))

        # The file `rel` as UTF-8 text, or nil when its bytes are not text by the rule of the sync: valid UTF-8 with no NUL
        # byte.
        def text(rel)
          bytes = read(rel)
          bytes.force_encoding(Encoding::UTF_8) unless Retrieval::Evidence::Text.classify(rel, bytes) == :attachment
        end

        # The path of the file with every link resolved.
        def real(rel) = File.realpath(path(rel))

        # The SHA-256 of the file, or nil when it is gone.
        def digest(rel) = exist?(rel) ? Digest::SHA256.file(path(rel)).hexdigest : nil

        # A store with INDEX.md and no store/index.json has not been imported yet.
        def legacy? = exist?(LEGACY_INDEX) && !exist?(INDEX)

        # Writes the whole file under a temporary name first, so a reader never sees half of it.
        def write(rel, bytes)
          full = path(rel)
          FileUtils.mkdir_p(File.dirname(full))
          draft = "#{full}.#{Process.pid}.tmp"
          File.binwrite(draft, bytes)
          File.rename(draft, full)
        end

        def delete(rel) = FileUtils.rm_f(path(rel))

        def own_file(dir)
          fixed = "#{dir}/#{Intent::FILE}"
          exist?(fixed) ? fixed : "#{dir}/#{File.basename(dir)}.md"
        end

        def intent_dirs = Dir.glob("store/*--*/", base: root).map { |dir| dir.chomp("/") }.sort

        # Every file of every intent folder that the selection reads, dot files included.
        def intent_files = intent_dirs.flat_map { |dir| files(dir) }

        def files(dir)
          intent_id = SyncSelection.intent_of(dir)
          selected = Dir.glob("**/*", File::FNM_DOTMATCH, base: path(dir)).select { |rel| @sync.selection.read?(rel, intent_id:) }
          selected.map { |rel| "#{dir}/#{rel}" }.select { |rel| kept?(rel) }.sort
        end

        # The store's versioning never holds its databases.
        def ignore_databases
          lines = exist?(IGNORE_FILE) ? read(IGNORE_FILE).lines(chomp: true) : []
          missing = IGNORED - lines
          write(IGNORE_FILE, (lines + missing).map { |line| "#{line}\n" }.join) if missing.any?
        end

        private

        def kept?(rel) = File.file?(path(rel)) && !File.basename(rel).match?(SKIPPED)
      end
    end
  end
end

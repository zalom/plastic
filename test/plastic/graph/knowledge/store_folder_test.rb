# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../test_helpers/resources_homes"

class KnowledgeStoreFolderTest < Plastic::TestCase
  StoreFolder = Plastic::Graph::Knowledge::StoreFolder

  def setup
    super
    @root = File.join(@home, "folder")
    @folder = StoreFolder.new(@root)
  end

  def test_a_written_file_reads_back_with_its_digest
    @folder.write("store/1--a/spec.md", "# Spec\n")

    assert_equal [true, "# Spec\n", Digest::SHA256.hexdigest("# Spec\n")],
      [@folder.exist?("store/1--a/spec.md"), @folder.read("store/1--a/spec.md"), @folder.digest("store/1--a/spec.md")]
    assert_empty Dir.glob("#{@root}/**/*.tmp")
  end

  def test_a_missing_file_has_no_digest
    assert_nil @folder.digest("store/1--a/spec.md")
    refute @folder.exist?("store")
  end

  def test_a_deleted_file_is_gone
    @folder.write("INDEX.md", "x")
    @folder.delete("INDEX.md")

    refute_path_exists @folder.path("INDEX.md")
  end

  def test_a_store_is_legacy_only_with_index_md_and_no_index_json
    states = [[]] + [%w[INDEX.md], %w[store/index.json]].map do |files|
      files.each { |rel| @folder.write(rel, "x") }
      @folder.legacy?
    end

    assert_equal [[], true, false], states
  end

  def test_intent_files_list_every_kept_file_of_every_intent_folder
    folder = StoreFolder.new(@root, sync: Plastic::Graph::Knowledge::SyncSettings.new(selection: Plastic::Graph::Knowledge::SyncSelection.new(types: %w[md bin], references: true, asked: []), remove_after_import: false, keep_resources_edits: false))
    %w[store/1--a/spec.md store/1--a/resources/references/.hidden store/1--a/delivery.lock store/1--a/.DS_Store store/2--b/resources/output/files/y.bin
      store/notes.md].each { |rel| folder.write(rel, "x") }

    assert_equal %w[store/1--a store/2--b], folder.intent_dirs
    assert_equal %w[store/1--a/resources/references/.hidden store/1--a/spec.md store/2--b/resources/output/files/y.bin], folder.intent_files
  end

  def test_intent_files_leave_out_the_kinds_the_selection_does_not_read
    %w[store/1--a/spec.md store/1--a/graph.json store/1--a/shot.png store/1--a/page.html
      store/1--a/references/notes.md].each { |rel| @folder.write(rel, "x") }

    assert_equal %w[store/1--a/graph.json store/1--a/spec.md], @folder.intent_files
  end

  def test_the_databases_are_ignored_once_beside_the_lines_already_there
    @folder.write(".gitignore", "notes/\n*.db\n")
    2.times { @folder.ignore_databases }

    assert_equal "notes/\n*.db\n*.db-journal\nbackups/\n", @folder.read(".gitignore")
  end

  def test_content_lock_files_are_kept_when_documents_are_read
    folder = StoreFolder.new(@root, sync: Plastic::Graph::Knowledge::SyncSettings.new(selection: Plastic::Graph::Knowledge::SyncSelection.new(types: %w[lock], references: false, asked: []), remove_after_import: false, keep_resources_edits: false))
    folder.write("store/1--a/resources/output/files/Gemfile.lock", "dependency versions")

    assert_includes folder.intent_files, "store/1--a/resources/output/files/Gemfile.lock"
  end

  # Text by the rule of the sync: valid UTF-8 with no NUL byte. Any other bytes are no text.
  def test_text_is_the_file_in_utf8_or_nil_when_its_bytes_are_not_text
    { "a.md" => "café\n", "page.html" => ResourcesHomes::PAGE, "cache.md" => ResourcesHomes::CACHE, "nul.md" => "a\0b" }.each { |rel, bytes| @folder.write(rel, bytes) }
    texts = %w[a.md page.html cache.md nul.md].map { |rel| @folder.text(rel) }

    assert_equal ["café\n", nil, nil, nil], texts
    assert_equal Encoding::UTF_8, texts.first.encoding
  end

  def test_a_new_ignore_file_lists_both_patterns
    @folder.ignore_databases

    assert_equal "*.db\n*.db-journal\nbackups/\n", @folder.read(".gitignore")
  end
end

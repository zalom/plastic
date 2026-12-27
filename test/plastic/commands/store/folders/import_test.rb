# frozen_string_literal: true

require_relative "../../../../test_helper"

class FoldersImportTest < Plastic::TestCase
  PNG = "\x89PNG\x00bytes".b

  def import(*options) = plastic("store", "folders", "import", *options, table: Plastic::CLI::TABLE)

  # A done intent whose folder holds one file of each kind the import reads into rows.
  def closed_intent(title = "Done")
    intent = open_intent(title, status: "done")
    write("#{intent.dir}/resources/references/notes.md", "# Notes\n")
    write("#{intent.dir}/resources/tmp/scratch.txt", "scratch\n")
    write("#{intent.dir}/resources/output/files/shot.png", PNG)
    write("#{intent.dir}/resources/output/reports/report.html", "<p>report</p>\n")
    intent
  end

  def kept = store_graphs.databases.fetch(:store).rows("SELECT name, sha256 FROM sqlar ORDER BY name").to_h { |row| [row["name"], row["sha256"]] }

  def documents = store_graphs.databases.fetch(:store).rows("SELECT path FROM documents ORDER BY path").map { |row| row["path"] }

  def sha(bytes) = Digest::SHA256.hexdigest(bytes)

  def test_the_import_reads_the_binary_scratch_reference_and_report_files_of_a_closed_intent_into_sqlar_with_their_sha256
    intent = closed_intent

    assert_equal 0, import.code
    dir = intent.dir

    assert_equal({ "#{dir}/resources/output/files/shot.png" => sha(PNG),
                   "#{dir}/resources/output/reports/report.html" => sha("<p>report</p>\n"),
                   "#{dir}/resources/references/notes.md" => sha("# Notes\n"),
                   "#{dir}/resources/tmp/scratch.txt" => sha("scratch\n") }, kept)
  end

  def test_the_import_keeps_the_text_of_scratch_and_references_out_of_the_documents
    closed_intent

    assert_equal 0, import.code

    assert_equal [], documents.grep(%r{resources/})
  end

  def test_the_import_leaves_an_open_intent_without_rows_for_its_scratch_files
    open = open_intent("Open", status: "in_progress")
    write("#{open.dir}/resources/tmp/scratch.txt", "scratch\n")
    closed_intent

    assert_equal 0, import.code

    assert_equal [], kept.keys.grep(/#{Regexp.escape(open.dir)}/)
  end

  def tree_in(root) = Dir.glob("**/*", File::FNM_DOTMATCH, base: File.join(root, "store")).sort

  def tree = tree_in(store_root)

  def exist?(rel) = File.exist?(File.join(store_root, rel))

  def test_the_import_refuses_and_removes_nothing_when_a_file_differs_from_its_row
    intent = closed_intent
    write("#{intent.dir}/spec.md", "# Spec\n\nChanged by hand.\n")
    before = tree
    result = import

    assert_equal [3, true, before], [result.code, result.err.include?("#{intent.dir}/spec.md"), tree]
  end

  def test_the_import_removes_the_files_and_folders_of_closed_intents_and_keeps_an_open_intent
    closed = closed_intent
    open = open_intent("Open", status: "in_progress")
    write("#{open.dir}/resources/tmp/scratch.txt", "scratch\n")
    write("#{closed.dir}/.DS_Store", "junk")

    assert_equal 0, import.code
    assert_equal [false, true, true], [exist?(closed.dir), exist?("#{open.dir}/resources/tmp/scratch.txt"), exist?("store/index.json")]
  end

  def test_the_removal_keeps_a_file_that_changed_after_the_check
    intent = closed_intent
    rel = "#{intent.dir}/resources/tmp/scratch.txt"
    checked = Plastic::Graph::Knowledge::Folders::Checked.new(files: { rel => sha("other\n") }, junk: [], problems: [])
    removed, _folders, kept, _bytes = Plastic::Graph::Knowledge::Folders::Removal.new(folder).call(checked, [intent.dir])

    assert_equal [0, [rel], true], [removed, kept, exist?(rel)]
  end

  # A done intent with a binary file in a home of its own; a preview copies committed files, so it cannot run in the test's home.
  def write_closed_intent(home)
    work = home_graphs(home).work
    intent = work.write_intent(title: "Done", status: "done")
    work.print_intent(intent.intent_id)
    file = File.join(home, "stores", "global", intent.dir, "resources/shot.png")
    FileUtils.mkdir_p(File.dirname(file))
    File.binwrite(file, PNG)
  end

  def test_a_dry_run_removes_no_file_and_prints_the_counts_of_a_real_run
    with_home do |home|
      write_closed_intent(home)
      before = tree_in(File.join(home, "stores", "global"))
      dry = call_in(home, "store", "folders", "import", "--dry-run")
      after = tree_in(File.join(home, "stores", "global"))
      real = call_in(home, "store", "folders", "import")

      assert_equal [0, before], [dry.code, after]
      assert_equal counts(dry.out).sub("preview: ", ""), counts(real.out)
    end
  end

  def counts(out) = out.lines.grep(/folders import:/).join

  def test_a_second_run_reads_nothing_and_removes_nothing
    closed_intent
    import
    again = import

    assert_equal 0, again.code
    assert_includes again.out, "read 0 files, checked 0, removed 0 files and 0 folders"
  end

  def backup_folders(home) = Dir.glob(File.join(home, "stores", "global", "backups", "*")).select { |path| File.directory?(path) }

  def test_a_real_run_takes_a_backup_first_and_a_dry_run_takes_none
    with_home do |home|
      write_closed_intent(home)
      call_in(home, "store", "folders", "import", "--dry-run")
      dry = backup_folders(home).size
      call_in(home, "store", "folders", "import")

      assert_equal [0, 1], [dry, backup_folders(home).size]
    end
  end
end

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

  def test_the_import_reads_the_text_of_the_core_files_into_documents
    intent = closed_intent("Spec")
    write("#{intent.dir}/spec.md", "# Spec\n\nChanged by hand.\n")
    assert_equal 0, import.code

    assert_includes documents, "spec.md"
    assert_includes store_graphs.databases.fetch(:store).row("SELECT body FROM documents WHERE path = ?", "spec.md").fetch("body"), "Changed by hand."
  end

  def test_the_import_leaves_an_open_intent_without_rows_for_its_scratch_files
    open = open_intent("Open", status: "in_progress")
    write("#{open.dir}/resources/tmp/scratch.txt", "scratch\n")
    closed_intent
    assert_equal 0, import.code

    assert_equal [], kept.keys.grep(/#{Regexp.escape(open.dir)}/)
  end
end

# frozen_string_literal: true

require_relative "../../../test_helper"
require_relative "../../../test_helpers/resources_homes"
require_relative "../../../../lib/plastic/commands/intent/repair"

# plastic intent repair and its dry run finish on intent folders that hold binary files. A binary file moves with its
# bytes where the layout puts it, and the links of a Markdown or HTML file whose bytes are not text are not read: each
# such file of the folders the call repairs gets one line.
class IntentRepairBinaryTest < Plastic::TestCase
  include ResourcesHomes

  fixtures :alpha_synced

  OTHER = "store/2--beta"
  # Binary files where agents leave them: a page saved compressed as .html, a cache file saved as .md, and .bin caches,
  # one outside the layout and one in it. The key is where each file is, the value where the layout puts it.
  BINARIES = {
    "#{INTENT}/resources/page.html" => "#{INTENT}/resources/tmp/page.html",
    "#{INTENT}/notes/cache.md" => "#{INTENT}/resources/tmp/notes/cache.md",
    "#{INTENT}/resources/cache/a.bin" => "#{INTENT}/resources/output/files/cache/a.bin",
    "#{OTHER}/resources/output/files/fit/cache/b.bin" => "#{OTHER}/resources/output/files/fit/cache/b.bin",
    "#{OTHER}/resources/references/downloads/page.html" => "#{OTHER}/resources/references/downloads/page.html"
  }.freeze

  def setup
    super
    write_old_layout
    write("#{OTHER}/plan.md", "# Beta plan\n")
    BINARIES.each_key { |rel| write(rel, bytes(rel)) }
  end

  def repair(*args) = plastic("intent", "repair", "--project", "global", *args, table: Plastic::CLI::TABLE)

  def bytes(rel) = rel.end_with?(".html") ? PAGE : CACHE

  def landed = BINARIES.values.to_h { |rel| [rel, File.binread(File.join(store_root, rel))] }

  def expected = BINARIES.values.to_h { |rel| [rel, bytes(rel)] }

  def unread(path) = "links not read in #{path}: #{Plastic::Graph::Knowledge::Repair::Plan::NOT_TEXT}"

  def test_the_dry_run_names_each_file_of_the_folder_whose_links_it_cannot_read
    result = repair("1", "--dry-run")

    assert_equal [0, ""], [result.code, result.err]
    assert_equal ["preview: #{unread("#{INTENT}/notes/cache.md")}", "preview: #{unread("#{INTENT}/resources/page.html")}"],
      result.out.lines(chomp: true).grep(/links not read/)
  end

  def test_the_repair_moves_each_binary_file_of_the_folder_with_its_bytes
    result = repair("1")

    assert_equal [0, "", [unread("#{INTENT}/notes/cache.md"), unread("#{INTENT}/resources/page.html")]],
      [result.code, result.err, result.out.lines(chomp: true).grep(/links not read/)]
    assert_equal expected, landed
  end

  def test_the_dry_run_and_the_repair_of_every_folder_finish_with_binary_files
    preview = repair("--all", "--dry-run")
    result = repair("--all")

    assert_equal [0, 0, ""], [preview.code, result.code, preview.err + result.err]
    assert_includes preview.out, "preview: #{unread("#{OTHER}/resources/references/downloads/page.html")}"
    assert_equal expected, landed
  end
end

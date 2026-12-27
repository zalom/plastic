# frozen_string_literal: true

require_relative "../../test_helper"
require_relative "../../../lib/plastic/hooks/script_writes"

# Whether the text of a script shows a call that writes a file or runs a command, and the words of it that look like
# paths.
class ScriptWritesTest < Minitest::Test
  def writes?(text, language = :program) = Plastic::Hooks::ScriptWrites.writes?(text, language)

  def words(text) = Plastic::Hooks::ScriptWrites.words(text)

  def test_a_write_call_in_each_language_is_caught
    [%(File.write("a.md", 1)), %(FileUtils.rm_rf("a")), %(File.open("a.md", "w") { |f| f << 1 }), %(Pathname("a").unlink),
      %(open("a.md", "w").write("x")), %(os.remove("a.md")), %(shutil.copy("b", "a")), %(Path("a").write_text("x")),
      %(fs.writeFileSync("a.md", "x")), %(require("fs").rmSync("a")), %(open(F, ">a.md")), %(unlink "a.md"),
      %(system("rm a.md")), "`rm a.md`", %(do shell script "rm a.md"), "%x(rm a.md)", %(open(my $f, ">", "a.md")),
      %(open(F, "| sort > a.md")), %(open("a.md", mode="a"))].each do |text|
      assert writes?(text), "#{text} writes"
    end
  end

  def test_a_read_in_each_language_is_left_alone
    [%(puts File.read("a.md")), %(print(open("a.md").read())), %(console.log(require("fs").readFileSync("a.md", "utf8"))),
      %(while (<>) { print if /x/ }), %(JSON.parse(File.read("a.json")).each { |row| p row }),
      "CSV.parse(File.read(f)[/```csv\\n(.*?)```/m, 1])", %(puts row.join("|")), %(puts format("%x", 255)), %(p x == "a"),
      %(puts rows.map { |h|"\#{h}" }), %(puts "| a | b |"), %(p open("a").read.split("|"))].each do |text|
      refute writes?(text), "#{text} reads"
    end
  end

  def test_awk_writes_when_it_prints_to_a_file_or_runs_a_command
    assert writes?(%({print > "a.md"}), :awk)
    assert writes?(%({system("rm a.md")}), :awk)
    refute writes?("$3 >= 480 {print $1}", :awk)
  end

  def test_the_words_are_the_paths_in_its_strings_and_its_rooted_words
    assert_equal ["/s/a.md", "b.md", "/s/c.md", "~/d.md", "$D/e.md"],
      words(%(File.write("/s/a.md", "x"); system("rm b.md"); open(F, ">/s/c.md"); File.write('~/d.md', "w"); x = "$D/e.md"))
  end

  def test_the_words_of_a_percent_literal_are_paths_too
    assert_equal ["spec.md", "/s/a.md", "b.md"], words("File.write(%q(spec.md), 1); FileUtils.rm(%w[/s/a.md b.md])")
    assert_empty words("puts %q(hello); x = %i[a b]")
  end

  def test_a_word_that_names_no_path_is_left_out
    assert_empty words(%(File.open(name, "w") { |f| f.write("hello") }; x = a/b))
  end

  def test_a_rooted_word_outside_a_string_is_a_path
    assert_equal ["/s/a.md"], words("FileUtils.touch /s/a.md")
  end
end

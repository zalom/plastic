# frozen_string_literal: true

require_relative "release_helper"

class InstallerReleaseArchiveEntryTest < Minitest::Test
  include ReleaseHelper

  def test_a_plain_file_keeps_its_name_and_counts_its_bytes
    entry = entry_of { |tar| tar.add_file_simple("package/VERSION", 0o644, 6) { |io| io.write("2.0.3\n") } }

    assert_equal ["package/VERSION", 6], [entry.checked_name, entry.content_bytes]
  end

  def test_a_directory_counts_no_bytes
    entry = entry_of { |tar| tar.mkdir("package", 0o755) }

    assert_equal 0, entry.content_bytes
  end

  def test_a_link_is_refused
    entry = entry_of { |tar| tar.add_symlink("package/link", "/etc/passwd", 0o777) }

    error = assert_raises(InstallerRelease::ArchiveError) { entry.checked_name }
    assert_equal "archive contains link package/link", error.message
  end

  def test_a_name_that_climbs_out_of_staging_is_refused
    entry = entry_of { |tar| tar.add_file_simple("package/../../evil", 0o644, 0) { nil } }

    error = assert_raises(InstallerRelease::ArchiveError) { entry.checked_name }
    assert_equal "archive path escapes staging", error.message
  end

  def test_an_absolute_name_is_refused
    entry = entry_of { |tar| tar.add_file_simple("/evil", 0o644, 0) { nil } }

    error = assert_raises(InstallerRelease::ArchiveError) { entry.checked_name }
    assert_equal "archive path is unsafe", error.message
  end

  def test_write_under_puts_a_file_below_the_root
    root = written { |tar| tar.add_file_simple("package/VERSION", 0o644, 6) { |io| io.write("2.0.3\n") } }

    assert_equal "2.0.3\n", File.read(File.join(root, "package", "VERSION"))
  end

  def test_write_under_makes_a_directory_entry
    root = written { |tar| tar.mkdir("package/bin", 0o755) }

    assert File.directory?(File.join(root, "package", "bin"))
  end

  def test_write_under_writes_nothing_for_an_extended_header_entry
    root = File.join(@root, "out")
    open_entry(header_only_archive("x")) { |entry| entry.write_under(root) }

    refute_path_exists root
  end

  def test_write_under_writes_nothing_for_a_global_header_entry
    root = File.join(@root, "out")
    open_entry(header_only_archive("g")) { |entry| entry.write_under(root) }

    refute_path_exists root
  end

  private

  # A tar of one hand-written header of `typeflag` with no data, then the empty file it describes and the two zero
  # blocks that end a tar, so no platform decides what its tar tool adds and every tar tool lists it.
  def header_only_archive(typeflag)
    path = File.join(@root, "header-#{typeflag}.tgz")
    headers = [tar_header("PaxHeader/#{typeflag}", typeflag), tar_header("file", "0")]
    Zlib::GzipWriter.open(path) { |gzip| gzip.write(*headers.map(&:to_s), "\0" * 1024) }
    path
  end

  def tar_header(name, typeflag)
    Gem::Package::TarHeader.new(name:, mode: 0o644, size: 0, mtime: 0, typeflag:, prefix: "", uid: 0, gid: 0, uname: "", gname: "")
  end

  def entry_of(&) = open_entry(tar_archive(&)) { |entry| entry }

  def written(&)
    root = File.join(@root, "out")
    open_entry(tar_archive(&)) { |entry| entry.write_under(root) }
    root
  end

  def open_entry(archive)
    Zlib::GzipReader.open(archive) { |gzip| yield InstallerRelease::ArchiveEntry.new(Gem::Package::TarReader.new(gzip).first) }
  end
end

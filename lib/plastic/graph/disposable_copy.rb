# frozen_string_literal: true

require "tmpdir"
require_relative "database"
require_relative "disposable_copy/store_tree"

module Plastic
  module Graph
    # A throwaway copy of one store and its home files, for a call that must
    # show what it would do and change nothing. The databases are snapshotted
    # with VACUUM INTO and the files are copied; a link to a file is copied
    # as a link to a copy of its target, and a link to a folder is refused.
    # The copy and its connections are gone when the block ends.
    class DisposableCopy
      # The home holds something the copy cannot hold safely.
      class Refused < StandardError; end

      def initialize(home, slug)
        @home = home
        @slug = slug
        @tree = nil
        @given = {}
      end

      def within
        Dir.mktmpdir("plastic-preview") do |root|
          @tree = StoreTree.new(@home, File.join(root, "home"), @slug).populate
          yield self
        ensure
          Database::ConnectionPool.release(root)
        end
      end

      # The home of the copy.
      def path = @tree.path

      # The path `given` read as the same path in the copy, when it starts with the original home as named or with its
      # links resolved; any other path stays as given. #original reads the copied path back as given.
      def copied(given)
        start = [@home, File.realpath(@home)].find { |home| given.start_with?("#{home}/") }
        return given unless start

        "#{path}/#{given.delete_prefix("#{start}/")}".tap { |copy| @given[copy] = given }
      end

      # The text with each copied path read as given, and the copy's path read as the original's.
      def original(text) = @given.reduce(text) { |read, (copy, given)| read.gsub(copy, given) }.gsub(path, @home)

      # Each file the call would add, change or remove, by original path.
      def changes = @tree.changes
    end
  end
end

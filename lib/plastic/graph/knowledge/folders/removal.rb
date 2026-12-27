# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      module Folders
        # Removes the files the check verified, and then the folders left empty. A file that changed after the check stays.
        class Removal
          def initialize(folder)
            @folder = folder
          end

          # `checked` is what the check found, `dirs` the folders of the closed intents; returns [files removed, folders removed, files kept, bytes].
          def call(checked, dirs)
            sizes = checked.files.to_h { |rel, sha| [rel, remove(rel, sha)] }
            checked.junk.each { |rel| @folder.delete(rel) }
            gone, kept = sizes.partition { |_rel, size| size }
            [gone.size, dirs.sum { |dir| empty_folders(dir) }, kept.map(&:first), gone.sum(&:last)]
          end

          private

          # The size of the file it removed, nil when the file no longer holds the bytes the check saw.
          def remove(rel, sha)
            return unless unchanged?(rel, sha)

            File.size(@folder.path(rel)).tap { @folder.delete(rel) }
          end

          def unchanged?(rel, sha) = @folder.digest(rel) == sha

          def empty_folders(dir)
            folders = Dir.glob("**/", base: @folder.path(dir)).map { |rel| "#{dir}/#{rel.chomp("/")}" }
            [*folders.sort_by { |rel| -rel.length }, dir].count { |rel| vanished?(rel) }
          end

          def vanished?(rel)
            path = @folder.path(rel)
            Dir.exist?(path) && Dir.empty?(path) && Dir.rmdir(path).zero?
          end
        end
      end
    end
  end
end

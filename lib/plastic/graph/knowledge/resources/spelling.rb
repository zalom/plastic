# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      module Resources
        # One spelling for the paths that differ only in letter case, which name one file on a disk that ignores letter
        # case, as a Mac's does by default: the first of them given. The sort spells each target this way, so the plan
        # reads the same on every disk.
        class Spelling
          # `path` with its letters in lower case; a path whose bytes are not valid in its encoding stays as it is.
          def self.key(path) = path.valid_encoding? ? path.downcase : path

          # `found`, each file that moves with its target, with each target spelled as a file of `files` that stays, or as the
          # first target, that differs from it only in letter case. `files` are every file of the folder.
          def self.targets(found, files)
            spelling = new([*(files - found.keys), *found.values])
            found.transform_values { |to| spelling.of(to) }
          end

          def initialize(paths)
            @first = paths.group_by { |path| Spelling.key(path) }.transform_values(&:first)
          end

          # The first given path that differs from `path` only in letter case, or `path` itself.
          def of(path) = @first.fetch(Spelling.key(path), path)
        end
      end
    end
  end
end

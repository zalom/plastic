# frozen_string_literal: true

module Plastic
  module Graph
    module Knowledge
      module Resources
        # One spelling for the paths that name one file on a Mac's default disk, which ignores letter case and Unicode
        # normalization: the first of them given. Such paths differ in letter case, as `A.md` and `a.md` do, or are the
        # NFC and NFD spellings of one name, hold combining marks in another order, or differ under Unicode's full case
        # rules, as capital and final sigma do. The sort spells each target this way, so the plan reads the same on every disk.
        class Spelling
          # `path`'s bytes read as UTF-8, whatever encoding it is labelled with, in the canonical caseless match of Unicode:
          # normalized to NFD, in the lower case of its full case rules, and normalized to NFC. A path whose bytes are not valid
          # UTF-8 is its own key, byte for byte: a Mac's disk accepts no such name.
          def self.key(path)
            text = String.new(path, encoding: Encoding::UTF_8)
            text.valid_encoding? ? text.unicode_normalize(:nfd).downcase(:fold).unicode_normalize(:nfc) : path.b
          end

          # `found`, each file that moves with its target, with each target spelled as a file of `files` that stays, or as the
          # first target, that names one file with it. `files` are every file of the folder.
          def self.targets(found, files)
            spelling = new([*(files - found.keys), *found.values])
            found.transform_values { |to| spelling.of(to) }
          end

          def initialize(paths)
            @first = paths.group_by { |path| Spelling.key(path) }.transform_values(&:first)
          end

          # The first given path that names one file with `path`, or `path` itself.
          def of(path) = @first.fetch(Spelling.key(path), path)
        end
      end
    end
  end
end

# frozen_string_literal: true

module Plastic
  module Hooks
    # The folder a shell command runs in, as far as its cd words show, with one level for each subshell. Nil stands for
    # the folder the hook was given; a relative path is read from it later. After a cd to a folder the words do not
    # show, a relative path names no known file.
    class ShellFolder
      ROOTED = %w[/ ~ $].freeze
      UNKNOWN = :unknown

      def initialize
        @levels = [nil]
      end

      # A subshell starts in the folder of the shell around it.
      def enter = @levels.push(@levels.last)

      # The end of a subshell takes the folder back to the one before it.
      def leave = (@levels.size > 1) && @levels.pop

      # Moves to the target, or to an unknown folder when the target is nil.
      def change(target) = @levels[-1] = (target && resolve(target)) || UNKNOWN

      # The word as a path read from the current folder: a rooted word as it is, any other word joined to the folder,
      # or nil when the folder is unknown.
      def resolve(word)
        folder = @levels.last
        return word if folder.nil? || word.start_with?(*ROOTED)

        File.join(folder, word) unless folder == UNKNOWN
      end
    end
  end
end

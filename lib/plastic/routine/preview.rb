# frozen_string_literal: true

require "shellwords"
require_relative "preview_output"
require_relative "../graph/disposable_copy"

module Plastic
  class Routine < CLI::Command
    # `previews` in a routine's class body gives the call a --dry-run switch.
    # A previewed call runs its whole chain in a disposable copy of the
    # store and says what it would have written; the original is never
    # touched. A chain with an agent workflow cannot preview, because the
    # agent's steps run outside the copy. `previews paths: [:name]` names the
    # arguments that may be an absolute path into the home: the preview reads
    # each as the same path in the copy, so it answers as the call does.
    module Preview
      # The class-body words.
      module Declaration
        def previews(paths: [])
          option :dry_run, switch: "--dry-run", text: "preview the call in a disposable copy", default: false
          @previews = true
          @preview_paths = paths
        end

        def previews? = @previews == true

        # The arguments the preview reads in the copy.
        def preview_paths = @preview_paths

        def declared_names = (options.any? { |option| option.name == :dry_run }) ? super + [:original_command] : super

        def preview_problems
          return [] unless previews?

          chain.keys.select { |key| chain.fetch(key).lane == "agent" }
            .map { |key| "#{key} is an agent workflow, and a call that previews cannot run one" }
        end
      end

      private

      def run_chain = finish(open_command_run)

      def previewing? = self.class.previews? && parsed[:dry_run]

      def preview
        Graph::DisposableCopy.new(scope.plastic_home, scope.slug).within { |copy| preview_in(copy) }
      rescue Graph::DisposableCopy::Refused => error
        output.raw(PreviewOutput::CLOSING)
        raise Refused, error.message
      end

      def preview_in(copy)
        enter(copy)
        run_shown(copy)
      rescue Refused, Failed => error
        raise error.rebuilt(copy.original(error.message))
      ensure
        leave
      end

      def run_shown(copy)
        run_chain
      ensure
        output.show(copy.changes)
      end

      def enter(copy)
        slug = scope.slug
        @kept = @workspace
        @copy = copy
        @output = PreviewOutput.new(output, copy, original_command)
        @workspace = CLI::Command::Workspace.new(environment, -> { copied_scope(copy, slug) })
      end

      def copied_scope(copy, slug)
        Scope.new(env: environment.env.to_h.merge("PLASTIC_HOME" => copy.path), home: environment.home, slug:, directory: environment.directory)
      end

      def leave = (@workspace = @kept)

      def preview_facts = parsed[:dry_run] ? { original_command:, **copied_paths } : {}

      def copied_paths = self.class.preview_paths.to_h { |name| [name, @copy.copied(parsed.fetch(name))] }

      def original_command = Shellwords.join(["plastic", *words.to_s.split, *argv.reject { |word| word == "--dry-run" }])
    end
  end
end

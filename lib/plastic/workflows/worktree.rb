# frozen_string_literal: true

module Plastic
  module Workflows
    # The code worktree of an intent: the repository the store's project names
    # in projects.yml, the folder under its .claude/worktrees and the branch.
    Worktree = Data.define(:repo, :path, :branch) do
      # :code when the project of the slug names a repository, else :general.
      def self.work(scope, slug = scope.slug) = scope.projects.fetch(slug, nil).to_s.empty? ? :general : :code

      # Nil when the store's project names no repository, such as the global store. The slug names another store than the call's own.
      def self.of(scope, intent, slug = scope&.slug)
        repo = scope&.projects&.fetch(slug, nil).to_s
        return nil if repo.empty?

        name = "#{intent.intent_id}--#{intent.slug}"
        new(repo:, path: File.join(repo, ".claude", "worktrees", name), branch: "plastic/#{name}")
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../scope"

module Plastic
  module Doctor
    # The stores whose store checks the doctor runs: the one that --project names, else the global store and every
    # project store.
    def self.stores(scope) = scope.named_slug.then { |named| named ? [named] : [Scope::GLOBAL, *scope.projects.keys].uniq }
  end
end

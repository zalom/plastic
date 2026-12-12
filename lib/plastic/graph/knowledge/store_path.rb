# frozen_string_literal: true

require_relative "../../layout"

module Plastic
  module Graph
    module Knowledge
      # What a path relative to a store folder names: the context view of an intent, its graph file or a file under its resources folder.
      module StorePath
        RESOURCE = %r{\Astore/[^/]+/#{Regexp.escape(Layout.resources_root)}/}

        module_function

        def context_view?(path) = path.match?(%r{\Astore/[^/]+/context\.json\z})

        def graph_file?(path) = path.match?(%r{\Astore/[^/]+/graph\.json\z})

        def resource?(path) = path.match?(RESOURCE)
      end
    end
  end
end

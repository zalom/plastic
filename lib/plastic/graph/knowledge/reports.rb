# frozen_string_literal: true

require_relative "../../layout"

module Plastic
  module Graph
    module Knowledge
      # The reports of a store that a sync reads: each one `plastic intent report` recorded for its intent, as a
      # `reported` line of the work log that no `removed` line of `plastic intent unreport` follows, and each one the
      # setting reports.mandatory names, in every intent. A mandatory name is a path inside resources/output/reports/; a
      # recorded path is a path inside the intent folder. The recorded reports load on the first question, from the
      # store bound with `recorded_from`.
      class Reports
        FOLDER = Layout.resource(:reports)
        # A `reported` line counts until a `removed` line of the same intent and path follows it.
        RECORDED = "SELECT intent_id, path FROM work_log r WHERE kind = 'reported' AND NOT EXISTS (SELECT 1 FROM work_log u " \
                   "WHERE u.kind = 'removed' AND u.intent_id = r.intent_id AND u.path = r.path AND u.position > r.position)"
        NOTHING = -> { [] }
        PARTS = ["", ".", ".."].freeze

        def self.none = new(mandatory: [])

        # The mandatory names of the setting, given as a list or as a comma value.
        def self.named(value) = (value.is_a?(Array) ? value : value.to_s.split(",")).map { |name| name.to_s.strip }.reject(&:empty?)

        def self.report?(rel) = rel.start_with?(FOLDER)

        # Whether `rel` is a links file at the root of the reports folder.
        def self.links?(rel) = report?(rel) && Layout.links_file?(rel.delete_prefix(FOLDER))

        # Why `rel` is no plain path inside resources/output/reports/, or nil. A plain path has no ., .. or empty part, and
        # an absolute path is judged by its parts first, so a path that would lead inside is not called outside.
        def self.path_problem(rel)
          return "#{rel} holds a . or .. part or an empty part; give the plain path inside the intent folder" if rel.delete_prefix("/").split("/", -1).intersect?(PARTS)
          return "#{rel} is an absolute path outside the intent folder; give the path inside the intent folder" if rel.start_with?("/")

          "#{rel} is not in #{FOLDER}; a report lives there" unless report?(rel)
        end

        attr_reader :mandatory

        def initialize(mandatory:, recorded: NOTHING)
          @mandatory = mandatory
          @recorded = recorded
        end

        # The same mandatory names, with the recorded reports read from the store `database`.
        def recorded_from(database)
          Reports.new(mandatory:, recorded: -> { database.rows(RECORDED).map { |row| [row.fetch("intent_id"), row.fetch("path")] } })
        end

        def listed?(intent_id, rel) = mandatory?(rel) || recorded?(intent_id, rel)

        def mandatory?(rel) = @mandatory.include?(rel.delete_prefix(FOLDER)) && Reports.report?(rel)

        def recorded?(intent_id, rel) = !intent_id.nil? && recorded.include?([intent_id, rel])

        # The folders below the reports folder that hold a recorded or mandatory report of the intent among `rels`. Every
        # file in such a folder, and below it, is a part of its report. The reports folder itself is no report's folder.
        def folders(intent_id, rels) = rels.select { |rel| listed?(intent_id, rel) }.map { |rel| "#{File.dirname(rel)}/" }.uniq - [FOLDER]

        private

        def recorded = (@recorded_pairs ||= @recorded.call.to_set)
      end
    end
  end
end

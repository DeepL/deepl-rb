# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # An example document: a document written in the language translated into, whose style, tone
    # and terminology translations can adapt to. Only fully imported documents exist; their
    # content cannot be retrieved.

    class ExampleDocument < Base
      attr_reader :example_document_id, :name, :source_language, :creation_time

      def initialize(example_document, *args)
        super(*args)
        @example_document_id = example_document['example_document_id']
        @name = example_document['name']
        @source_language = example_document['source_language']
        @creation_time = Utils::TimeParser.parse_optional_utc_time(
          example_document['creation_time']
        )
      end

      def to_s
        "#{example_document_id} - #{name}"
      end
    end
  end
end

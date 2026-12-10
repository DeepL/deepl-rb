# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Requests
    module ExampleDocument
      class Find < TranslationMemory::Base
        attr_reader :example_document_id

        def initialize(api, example_document_id, options = {})
          super(api, options)
          @example_document_id = example_document_id
        end

        def request
          build_example_document(*execute_request_with_retries(get_request))
        end

        def to_s
          "GET #{uri.request_uri}"
        end

        private

        def build_example_document(request, response)
          data = JSON.parse(response.body)
          Resources::ExampleDocument.new(data, request, response)
        end

        def path
          "example_documents/#{escape_path_segment(example_document_id)}"
        end
      end
    end
  end
end

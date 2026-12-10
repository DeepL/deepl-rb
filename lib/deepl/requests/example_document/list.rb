# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Requests
    module ExampleDocument
      class List < TranslationMemory::Base
        accepts_options :page, :page_size

        def initialize(api, options = {})
          super
        end

        def request
          build_example_document_list(*execute_request_with_retries(get_request))
        end

        def to_s
          "GET #{uri.request_uri}"
        end

        private

        def build_example_document_list(request, response)
          data = JSON.parse(response.body)
          data['example_documents'].map do |document|
            Resources::ExampleDocument.new(document, request, response)
          end
        end

        def query_params
          self.class.accepted_options.each_with_object({}) do |option_name, params|
            value = option(option_name)
            params[option_name] = value.to_s unless value.nil?
          end
        end

        def path
          'example_documents'
        end
      end
    end
  end
end

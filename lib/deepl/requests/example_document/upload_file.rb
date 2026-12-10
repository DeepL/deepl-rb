# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Requests
    module ExampleDocument
      ##
      # The upload of an example document to the pre-signed URL of its import job. Same as the
      # translation memory upload, but without a declared content type it sends
      # +application/octet-stream+.

      class UploadFile < TranslationMemory::UploadFile
        DEFAULT_CONTENT_TYPE = 'application/octet-stream'

        def initialize(api, upload_url, file_content, content_type = DEFAULT_CONTENT_TYPE)
          super(api, upload_url, file_content, content_type || DEFAULT_CONTENT_TYPE)
        end
      end
    end
  end
end

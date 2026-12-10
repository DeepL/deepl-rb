# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # A newly created example document import job. The file must be uploaded to `upload_url`
    # before `expires_at`, processing starts once the upload is detected.

    class ExampleDocumentImport < Base
      attr_reader :job_id, :upload_url, :expires_at

      def initialize(example_document_import, *args)
        super(*args)
        @job_id = example_document_import['job_id']
        @upload_url = example_document_import['upload_url']
        @expires_at = Utils::TimeParser.parse_optional_utc_time(
          example_document_import['expires_at']
        )
      end

      def to_s
        "ExampleDocumentImport: ID: #{job_id}"
      end
    end
  end
end

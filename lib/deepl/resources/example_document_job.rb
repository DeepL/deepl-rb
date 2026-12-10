# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # The outcome of an example document import job.

    class ExampleDocumentJobResult
      STATUS_AWAITING_INPUT = 'awaiting_input'
      STATUS_PROCESSING = 'processing'
      STATUS_COMPLETED = 'completed'
      STATUS_FAILED = 'failed'
      STATUS_EXPIRED = 'expired'

      # +status+ is kept as the API's string, also for a value not listed above.
      # +example_document_id+ and +skipped_chunk_count+ are set on completed jobs only; a non-zero
      # +skipped_chunk_count+ (passages that were not stored) does not mean the import failed.
      attr_reader :status, :required_action, :error_message, :example_document_id,
                  :skipped_chunk_count

      def initialize(result)
        status_metadata = result['status_metadata'] || {}
        error = result['error'] || {}

        @status = result['status']
        @required_action = status_metadata['required_action']
        @error_message = error['message']
        @example_document_id = result['example_document_id']
        @skipped_chunk_count = result['skipped_chunk_count']
      end

      ##
      # Checks if the job terminated: its status is +completed+, +failed+ or +expired+. Note that
      # this could be due to an error as well, but means no further waiting is necessary.
      #
      # @return [true] if so

      def finished?
        [STATUS_COMPLETED, STATUS_FAILED, STATUS_EXPIRED].include?(status)
      end

      ##
      # Checks if the job is still waiting for the file to be uploaded. Note that the API detects
      # an upload asynchronously, so a job keeps reporting this status for a while after its file
      # has been uploaded.
      #
      # @return [true] if so

      def awaiting_input?
        status == STATUS_AWAITING_INPUT
      end

      ##
      # Checks if there was an error during the job, including it having expired.
      #
      # @return [true] if so

      def error?
        [STATUS_FAILED, STATUS_EXPIRED].include?(status)
      end

      def to_s
        "ExampleDocumentJobResult: Status: #{status} - Error message: #{error_message}"
      end
    end

    ##
    # Status of an example document import job. The API returns exactly one result.

    class ExampleDocumentJob < Base
      OPERATION_IMPORT = 'import'

      attr_reader :job_id, :product, :operation, :creation_time, :updated_time, :results,
                  :display_name, :source_content_type, :source_content_length

      def initialize(job, *args)
        super(*args)
        extract_basic_fields(job)
        extract_parameters(job)
        @results = (job['results'] || []).map { |result| ExampleDocumentJobResult.new(result) }
      end

      ##
      # The single result of the job, or nil if the API returned none.
      #
      # @return [DeepL::Resources::ExampleDocumentJobResult, nil]

      def result
        results.first
      end

      def status
        result&.status
      end

      ##
      # The ID of the example document the import created, set once the job is completed.
      #
      # @return [String, nil]

      def example_document_id
        result&.example_document_id
      end

      def finished?
        result ? result.finished? : false
      end

      def awaiting_input?
        result ? result.awaiting_input? : false
      end

      def error?
        result ? result.error? : false
      end

      ##
      # Checks if the job succeeded: its status is +completed+. Unlike +finished?+, this is
      # false for a failed or expired job.
      #
      # @return [Boolean]

      def done?
        status == ExampleDocumentJobResult::STATUS_COMPLETED
      end

      ##
      # Checks if the job has not failed: its status is not +failed+ or +expired+. Also true
      # while the job is still running.
      #
      # @return [Boolean]

      def ok?
        !error?
      end

      def error_message
        result&.error_message
      end

      def to_s
        "ExampleDocumentJob: #{operation} - ID: #{job_id} - Status: #{status}"
      end

      private

      def extract_basic_fields(job)
        @job_id = job['job_id']
        @product = job['product']
        @operation = job['operation']
        @creation_time = Utils::TimeParser.parse_optional_utc_time(job['creation_time'])
        @updated_time = Utils::TimeParser.parse_optional_utc_time(job['updated_time'])
      end

      def extract_parameters(job)
        parameters = job['parameters'] || {}
        source_file = job['source_file'] || {}

        @display_name = parameters['display_name']
        @source_content_type = source_file['content_type']
        @source_content_length = source_file['content_length']
      end
    end
  end
end

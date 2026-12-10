# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Utils
    # Requests, polling and ID handling behind the example document methods of DeepL::Client.
    # @api private
    class ExampleDocumentOperations # rubocop:disable Metrics/ClassLength
      # Time to wait between two status queries of an import job.
      JOB_POLLING_INTERVAL_SECONDS = 5

      def initialize(api)
        @api = api
      end

      def list(options = {})
        DeepL::Requests::ExampleDocument::List.new(@api, options).request
      end

      def find(example_document, options = {})
        DeepL::Requests::ExampleDocument::Find.new(
          @api, extract_example_document_id(example_document), options
        ).request
      end

      def destroy(example_document, options = {})
        DeepL::Requests::ExampleDocument::Destroy.new(
          @api, extract_example_document_id(example_document), options
        ).request
      end

      def create_import(file_name, content_length, content_type: nil, display_name: nil,
                        extra_body_parameters: nil)
        options = { content_type: content_type, display_name: display_name,
                    extra_body_parameters: extra_body_parameters }.compact
        DeepL::Requests::ExampleDocument::CreateImport.new(
          @api, file_name, content_length, options
        ).request
      end

      def upload_file(example_document_import, file_content, content_type: nil)
        DeepL::Requests::ExampleDocument::UploadFile.new(
          @api, extract_upload_url(example_document_import), file_content, content_type
        ).request
      end

      def find_job(job, options = {})
        DeepL::Requests::ExampleDocument::FindJob.new(@api, extract_job_id(job), options).request
      end

      # Yields each status it receives, if a block is given.
      def wait_until_job_done(job, timeout_s: nil, &on_status)
        deadline = timeout_s.nil? ? nil : monotonic_time + timeout_s
        job_status = find_job(job).tap { |status| on_status&.call(status) }
        until job_status.finished?
          interval = polling_interval_until(deadline, timeout_s)
          log_job_polling(interval)
          sleep(interval)
          job_status = find_job(job).tap { |status| on_status&.call(status) }
        end
        raise_job_error(job_status) if job_status.error?

        job_status
      end

      def import_from_filepath(input_file_path, display_name: nil, timeout_s: nil,
                               content_type: nil, extra_body_parameters: nil)
        check_input_file(input_file_path)
        with_job_error do |progress|
          file_content = read_input_file(input_file_path)
          raise ArgumentError, "File #{input_file_path} is empty" if file_content.empty?

          created = create_import(File.basename(input_file_path), file_content.bytesize,
                                  content_type: content_type, display_name: display_name,
                                  extra_body_parameters: extra_body_parameters)
          upload_and_wait(created, file_content, content_type, timeout_s, progress)
        end
      end

      private

      def extract_example_document_id(example_document)
        id = if example_document.is_a?(Resources::ExampleDocument)
               example_document.example_document_id
             else
               example_document
             end
        raise ArgumentError, 'Example document ID must not be empty' if blank?(id)

        id
      end

      def extract_job_id(job)
        id = job.is_a?(Resources::ExampleDocumentJob) ? job.job_id : job
        raise ArgumentError, 'Job ID must not be empty' if blank?(id)

        id
      end

      def extract_upload_url(example_document_import)
        if example_document_import.is_a?(Resources::ExampleDocumentImport)
          example_document_import.upload_url
        else
          example_document_import
        end
      end

      def blank?(value)
        value.nil? || value.empty?
      end

      def upload_and_wait(created, file_content, content_type, timeout_s, progress)
        progress[:job_id] = created.job_id
        upload_file(created, file_content, content_type: content_type)
        wait_until_job_done(created.job_id, timeout_s: timeout_s) { progress[:job] = _1 }
      end

      # Wraps every failure of the block in an ExampleDocumentJobError carrying
      # +progress[:job_id]+ (set once the job was created) and +progress[:job]+ (its last status).
      def with_job_error
        progress = {}
        yield progress
      rescue StandardError => e
        prefix = 'Error occurred during the example document import'
        # A failed job's error from the wait already starts with the prefix.
        message = e.message.start_with?(prefix) ? e.message : "#{prefix}: #{e.message}"
        raise Exceptions::ExampleDocumentJobError.new(message, progress[:job_id],
                                                      progress[:job], e)
      end

      def check_input_file(input_file_path)
        return if File.exist?(input_file_path)

        raise ArgumentError, "No file found at #{input_file_path}"
      end

      def read_input_file(input_file_path)
        File.binread(input_file_path)
      rescue SystemCallError, IOError => e
        raise Exceptions::Error, "Could not read #{input_file_path}: #{e.message}"
      end

      def log_job_polling(interval)
        @api.configuration.logger&.info('Rechecking example document job status after sleeping ' \
                                        "for #{format('%.2f', interval)} seconds.")
      end

      def monotonic_time
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      # The polling interval, cut to the time left until +deadline+ so that a wait never runs
      # past +timeout_s+.
      def polling_interval_until(deadline, timeout_s)
        return JOB_POLLING_INTERVAL_SECONDS if deadline.nil?

        remaining = deadline - monotonic_time
        raise_timeout_error(timeout_s) if remaining <= 0

        [JOB_POLLING_INTERVAL_SECONDS, remaining].min
      end

      def raise_timeout_error(timeout_s)
        raise Exceptions::Error,
              "Manual timeout of #{timeout_s}s exceeded for the example document job"
      end

      def raise_job_error(job_status)
        raise Exceptions::Error,
              'Error occurred during the example document import: ' \
              "#{job_status.error_message || job_status.status}"
      end
    end
  end
end

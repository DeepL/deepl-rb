# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

require_relative 'offline_helper'

describe 'DeepL::Client example documents' do
  let(:client) { api_client }
  let(:upload_url) { 'https://storage.example.test/upload?sig=abc' }
  let(:document_id) { '32f1815a-be0b-4ed8-9e73-d375f0131295' }
  let(:document_json) do
    { example_document_id: document_id, name: 'Member newsletter', source_language: 'de',
      creation_time: '2026-11-19T09:38:46.107Z' }
  end
  let(:document) do
    DeepL::Resources::ExampleDocument.new({ 'example_document_id' => document_id }, nil, nil)
  end

  def job_json(status, **result)
    { job_id: 'j-1', product: 'example_document', operation: 'import',
      creation_time: '2026-11-19T09:37:09.355Z', updated_time: '2026-11-19T09:38:46.107Z',
      source_file: { content_type: 'text/plain', content_length: 1070 },
      parameters: { display_name: 'Member newsletter' },
      results: [{ status: status }.merge(result)] }
  end

  def stub_job(*replies)
    stub_request(:get, url('/v3/example_documents/jobs/j-1')).with(headers: json_headers)
                                                             .to_return(*replies)
  end

  def no_authorization
    ->(request) { !request.headers.key?('Authorization') }
  end

  describe '#create_example_document_import' do
    it 'sends only the source file name and length by default' do
      stub_request(:post, url('/v3/example_documents/import'))
        .with(body: { source_file: { file_name: 'a.txt', content_length: 12 } }.to_json,
              headers: json_headers)
        .to_return(reply({ job_id: 'j-1', upload_url: upload_url }, 202))

      client.create_example_document_import('a.txt', 12)
    end

    it 'sends the content type and display name and parses the 202 reply' do # rubocop:disable RSpec/ExampleLength
      stub_request(:post, url('/v3/example_documents/import'))
        .with(body: { source_file: { file_name: 'member-newsletter.txt', content_length: 1070,
                                     content_type: 'text/plain' },
                      parameters: { display_name: 'Member newsletter' } })
        .to_return(reply({ job_id: 'j-1', upload_url: upload_url,
                           expires_at: '2026-11-19T09:52:09.410Z' }, 202))

      created = client.create_example_document_import('member-newsletter.txt', 1070,
                                                      content_type: 'text/plain',
                                                      display_name: 'Member newsletter')

      expect([created.class, created.job_id, created.upload_url, created.expires_at])
        .to eq([DeepL::Resources::ExampleDocumentImport, 'j-1', upload_url,
                Time.utc(2026, 11, 19, 9, 52, 9.41r)])
    end

    it 'raises ArgumentError for an empty file name or a length of 0 without a request' do
      expect { client.create_example_document_import('', 10) }
        .to raise_error(ArgumentError, /file_name/)
      expect { client.create_example_document_import('a.txt', 0) }
        .to raise_error(ArgumentError, /content_length/)
    end
  end

  describe '#list_example_documents' do
    it 'sends no query by default and parses the spec example' do # rubocop:disable RSpec/ExampleLength
      second = { example_document_id: '2c4f8a16-7d3b-4e59-a1c0-6b9d5e8f3a72',
                 name: 'Annual report 2025', source_language: 'en',
                 creation_time: '2026-10-15T09:40:40.922Z' }
      stub_request(:get, url('/v3/example_documents')).with(headers: json_headers)
                                                      .to_return(reply(example_documents:
                                                                          [document_json, second],
                                                                       total_count: 2))

      documents = client.list_example_documents

      expect(documents.map { [_1.example_document_id, _1.name, _1.source_language] })
        .to eq([[document_id, 'Member newsletter', 'de'],
                [second[:example_document_id], 'Annual report 2025', 'en']])
      expect(documents.first.creation_time).to eq(Time.utc(2026, 11, 19, 9, 38, 46.107r))
    end

    it 'sends page and page_size in the query' do
      stub_request(:get, url('/v3/example_documents?page=1&page_size=5'))
        .to_return(reply(example_documents: []))

      client.list_example_documents(page: 1, page_size: 5)
    end
  end

  describe '#get_example_document and #delete_example_document' do
    it 'send the ID in the path, for an ID or an ExampleDocument' do
      stub_request(:get, url("/v3/example_documents/#{document_id}"))
        .with(headers: json_headers).to_return(reply(document_json))
      stub_request(:delete, url("/v3/example_documents/#{document_id}"))
        .with(headers: json_headers).to_return(status: 204)

      expect([client.get_example_document(document_id).name,
              client.get_example_document(document).name]).to all(eq('Member newsletter'))
      expect([client.delete_example_document(document_id),
              client.delete_example_document(document)]).to eq([nil, nil])
    end

    ['', nil].each do |id|
      it "raise ArgumentError for the ID #{id.inspect} without sending a request" do
        expect do
          client.get_example_document(id)
        end.to raise_error(ArgumentError, /must not be empty/)
        expect { client.delete_example_document(id) }
          .to raise_error(ArgumentError, /must not be empty/)
        expect { client.get_example_document_job(id) }
          .to raise_error(ArgumentError, /must not be empty/)
      end
    end
  end

  describe '#upload_example_document_file' do
    it 'sends the content without credentials, by default as application/octet-stream' do
      stub_request(:put, upload_url)
        .with(body: Fixtures::BINARY_CONTENT,
              headers: { 'Content-Type' => 'application/octet-stream' }, &no_authorization)
        .to_return(status: 200)

      expect(client.upload_example_document_file(upload_url, Fixtures::BINARY_CONTENT)).to be_nil
    end

    it 'takes the URL from an import and sends the given content type' do
      created = DeepL::Resources::ExampleDocumentImport.new({ 'upload_url' => upload_url }, nil,
                                                            nil)
      stub_request(:put, upload_url).with(body: 'text', headers: { 'Content-Type' => 'text/plain' })
                                    .to_return(status: 200)

      client.upload_example_document_file(created, 'text', content_type: 'text/plain')
    end
  end

  describe '#get_example_document_job' do
    it 'parses a completed job' do
      stub_job(reply(job_json('completed', example_document_id: document_id,
                                           skipped_chunk_count: 3)))

      job = client.get_example_document_job('j-1')

      expect([job.status, job.done?, job.ok?, job.example_document_id,
              job.result.skipped_chunk_count, job.display_name, job.source_content_type,
              job.source_content_length])
        .to eq(['completed', true, true, document_id, 3, 'Member newsletter', 'text/plain', 1070])
    end

    it 'parses a failed job with its error message' do
      stub_job(reply(job_json('failed',
                              error: { message: 'The uploaded document could not be read.' })))

      job = client.get_example_document_job('j-1')

      expect([job.status, job.ok?, job.done?, job.error_message, job.example_document_id])
        .to eq(['failed', false, false, 'The uploaded document could not be read.', nil])
    end

    it 'keeps an unknown status as a string' do
      stub_job(reply(job_json('paused')))

      job = client.get_example_document_job(
        DeepL::Resources::ExampleDocumentJob.new({ 'job_id' => 'j-1' }, nil, nil)
      )

      expect([job.status, job.finished?, job.done?, job.ok?]).to eq(['paused', false, false, true])
    end
  end

  describe '#wait_until_example_document_job_done' do
    it 'polls until the job is completed' do
      stub = stub_job(reply(job_json('awaiting_input')), reply(job_json('completed')))
      allow(client.send(:example_documents)).to receive(:sleep)

      expect(client.wait_until_example_document_job_done('j-1').status).to eq('completed')
      expect(stub).to have_been_requested.twice
    end

    it 'raises Error with the API message when the job failed' do
      stub_job(reply(job_json('failed', error: { message: 'bad file' })))

      expect { client.wait_until_example_document_job_done('j-1') }
        .to raise_error(DeepL::Exceptions::Error, /import: bad file/)
    end

    it 'raises Error when timeout_s is exceeded' do
      stub_job(reply(job_json('processing')))

      expect { client.wait_until_example_document_job_done('j-1', timeout_s: 0) }
        .to raise_error(DeepL::Exceptions::Error, /timeout of 0s exceeded/)
    end
  end

  describe '#import_example_document_from_filepath' do
    include_context 'with a temporary directory'

    let(:path) { File.join(temp_dir, 'newsletter.txt').tap { File.write(_1, 'text') } }

    it 'creates the job, uploads the file and waits for the job' do # rubocop:disable RSpec/ExampleLength
      stub_request(:post, url('/v3/example_documents/import'))
        .with(body: { source_file: { file_name: 'newsletter.txt', content_length: 4,
                                     content_type: 'text/plain' },
                      parameters: { display_name: 'News' } })
        .to_return(reply({ job_id: 'j-1', upload_url: upload_url }, 202))
      stub_request(:put, upload_url).with(body: 'text', headers: { 'Content-Type' => 'text/plain' })
                                    .to_return(status: 200)
      stub_job(reply(job_json('completed', example_document_id: document_id)))

      job = client.import_example_document_from_filepath(path, display_name: 'News',
                                                               content_type: 'text/plain',
                                                               timeout_s: 10)

      expect([job.done?, job.example_document_id]).to eq([true, document_id])
    end

    it 'raises ArgumentError for a missing file without sending a request' do
      expect { client.import_example_document_from_filepath(File.join(temp_dir, 'missing.txt')) }
        .to raise_error(ArgumentError, /No file found/)
    end

    it 'raises ExampleDocumentJobError for an empty file without sending a request' do
      File.write(path, '')

      expect { client.import_example_document_from_filepath(path) }
        .to raise_error(DeepL::Exceptions::ExampleDocumentJobError, /is empty/) { |e|
          expect([e.job_id, e.job, e.cause]).to match([nil, nil, be_a(ArgumentError)])
        }
    end

    it 'raises ExampleDocumentJobError for an unreadable file without a request' do
      expect { client.import_example_document_from_filepath(temp_dir) }
        .to raise_error(DeepL::Exceptions::ExampleDocumentJobError, /Could not read/) { |error|
          expect([error.job_id, error.cause.cause]).to match([nil, be_a(Errno::EISDIR)])
        }
    end

    it 'raises ExampleDocumentJobError with the job ID but no job when the upload fails' do
      stub_request(:post, url('/v3/example_documents/import'))
        .to_return(reply({ job_id: 'j-1', upload_url: upload_url }, 202))
      stub_request(:put, upload_url).to_return(status: 403)

      expect { client.import_example_document_from_filepath(path) }
        .to raise_error(DeepL::Exceptions::ExampleDocumentJobError) { |e|
          expect([e.job_id, e.job, e.http_status_code]).to eq(['j-1', nil, 403])
        }
    end

    it 'raises ExampleDocumentJobError with the job when the import job fails' do
      stub_request(:post, url('/v3/example_documents/import'))
        .to_return(reply({ job_id: 'j-1', upload_url: upload_url }, 202))
      stub_request(:put, upload_url).to_return(status: 200)
      stub_job(reply(job_json('failed', error: { message: 'bad file' })))

      expect { client.import_example_document_from_filepath(path) }
        .to raise_error(DeepL::Exceptions::ExampleDocumentJobError, /import: bad file/) { |e|
          expect([e.job_id, e.job.status, e.cause]).to match(['j-1', 'failed',
                                                              be_a(DeepL::Exceptions::Error)])
        }
    end
  end
end

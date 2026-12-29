# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

require_relative 'real_api_helper'

describe 'DeepL::Client example documents' do
  include_context 'with a temporary directory'

  let(:client) { real_api_client }

  it 'sends the example document requests: import, get, list, delete' do
    name = unique_name('example-document')
    path = File.join(temp_dir, 'example.txt')
    File.write(path, "Liebe Mitglieder,\n\nwir freuen uns, euch zum Sommerfest einzuladen.\n")
    document_id = nil
    begin
      job = QuotaRetry.retry_while_quota_exceeded(
        clean_up: -> { QuotaRetry.delete_stale_example_documents(client) }
      ) { client.import_example_document_from_filepath(path, display_name: name, timeout_s: 180) }
      document_id = job.example_document_id
      expect([job.operation, job.status, job.done?, document_id.class])
        .to eq(['import', 'completed', true, String])

      fetched = client.get_example_document(document_id)
      expect([fetched.example_document_id, fetched.name]).to eq([document_id, name])
      expect(found_on_any_page?(document_id) do |page|
        client.list_example_documents(page: page, page_size: 100).map(&:example_document_id)
      end).to be(true)

      expect(client.delete_example_document(fetched)).to be_nil
      document_id = nil
    ensure
      delete_quietly { client.delete_example_document(document_id) } unless document_id.nil?
    end
  end
end

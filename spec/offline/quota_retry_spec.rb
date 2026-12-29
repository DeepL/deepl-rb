# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

require_relative 'offline_helper'
require_relative '../quota_retry'

# The real-API suite's retry on HTTP 456, without requests or waiting.
describe QuotaRetry do
  let(:waits) { [] }
  let(:wait) { ->(seconds) { waits << seconds } }
  let(:quota_error) { DeepL::Exceptions::QuotaExceeded.new(Struct.new(:code, :body).new(456, '')) }

  # Raises +error+ for the first +failures+ calls, then returns 'created'.
  def create_after(failures, error = quota_error)
    calls = 0
    lambda do
      calls += 1
      raise error if calls <= failures

      'created'
    end
  end

  it 'retries after 10 to 30 s and cleans up once before the first retry' do
    create = create_after(2)
    clean_ups = 0
    result = described_class.retry_while_quota_exceeded(clean_up: -> { clean_ups += 1 },
                                                        wait: wait) { create.call }
    expect([result, clean_ups, waits.size]).to eq(['created', 1, 2])
    expect(waits).to all(be_between(10, 30))
  end

  it 'retries an example document import that created no job' do
    import_error = DeepL::Exceptions::ExampleDocumentJobError.new('failed', nil, nil, quota_error)
    allow(import_error).to receive(:cause).and_return(quota_error)
    create = create_after(1, import_error)
    expect(described_class.retry_while_quota_exceeded(wait: wait) { create.call }).to eq('created')
  end

  it 'gives up after 3 minutes of waiting and keeps the original error' do
    expect { described_class.retry_while_quota_exceeded(wait: wait) { raise quota_error } }
      .to raise_error(QuotaRetry::StillExceeded, /quota as exceeded.*Quota exceeded/) { |error|
        expect(error.cause).to be(quota_error)
      }
    expect(waits.sum).to be_between(150, 180)
  end

  it 'ignores a failing cleanup' do
    create = create_after(1)
    expect(described_class.retry_while_quota_exceeded(clean_up: -> { raise 'down' }, wait: wait) do
      create.call
    end).to eq('created')
  end

  it 'does not retry other errors or an import whose job was created' do
    job_error = DeepL::Exceptions::ExampleDocumentJobError.new('failed', 'job-1', nil, quota_error)
    allow(job_error).to receive(:cause).and_return(quota_error)
    [DeepL::Exceptions::AuthorizationFailed.new(nil), job_error].each do |error|
      expect { described_class.retry_while_quota_exceeded(wait: wait) { raise error } }
        .to raise_error(error)
    end
    expect(waits).to be_empty
  end

  it 'counts only resources of this suite older than 1 hour as stale' do
    now = Time.utc(2026, 12, 29, 12)
    ours = 'sdktest-ruby-202612281054-abc123-example-document'
    expect([described_class.stale?(ours, now - 3660, now),
            described_class.stale?(ours, now - 3540, now), described_class.stale?(ours, nil, now),
            described_class.stale?('sdktest-java-202612281054-abc123-memory', now - 36_000, now),
            described_class.stale?('customer document', now - 36_000, now)])
      .to eq([true, false, false, false, false])
  end
end

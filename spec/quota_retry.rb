# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

# Retry for the real-API suite while the API answers HTTP 456 (quota exceeded) to the creation of
# an example document or translation memory. All client library pipelines share one test account
# with a limit on the number of stored items, so overlapping runs can reach it briefly. A quota
# error that lasts longer still fails the test.
module QuotaRetry
  extend self

  # Prefix of the names of all resources this suite creates.
  NAME_PREFIX = 'sdktest-ruby-'
  # Age after which no running test uses a resource of this suite any more.
  STALE_AGE_S = 3600
  # Longest total wait before giving up.
  RETRY_LIMIT_S = 180

  class StillExceeded < StandardError; end

  # Returns the block's value, retrying it after a random wait of 10 to 30 seconds while it fails
  # with HTTP 456 and created nothing. +clean_up+ runs once before the first retry; its failure is
  # ignored. +wait+ and +random+ exist for the offline examples.
  def retry_while_quota_exceeded(clean_up: nil, limit_s: RETRY_LIMIT_S, wait: method(:sleep),
                                 random: Random)
    waited = 0
    begin
      yield
    rescue DeepL::Exceptions::Error => e
      delay = next_delay(e, waited, limit_s, random)
      run_quietly(&clean_up) if waited.zero? && clean_up
      wait.call(delay)
      waited += delay
      retry
    end
  end

  # Whether +name+ and +creation_time+ belong to a resource that an earlier run of this suite
  # left behind.
  def stale?(name, creation_time, now = Time.now)
    name.to_s.start_with?(NAME_PREFIX) && !creation_time.nil? && now - creation_time > STALE_AGE_S
  end

  def delete_stale_example_documents(client)
    delete_stale(->(page) { client.list_example_documents(page: page, page_size: 100) }) do |doc|
      client.delete_example_document(doc.example_document_id)
    end
  end

  def delete_stale_translation_memories(client)
    delete_stale(->(page) { client.list_translation_memories(page: page, page_size: 100) }) do |tm|
      client.delete_translation_memory(tm.translation_memory_id)
    end
  end

  private

  # The wait before the next attempt; raises +error+ if it is no quota error, and a StillExceeded
  # with +error+ as its cause if the wait would exceed +limit_s+.
  def next_delay(error, waited, limit_s, random)
    raise error unless quota_exceeded?(error)

    delay = 10 + (20 * random.rand)
    return delay if waited + delay <= limit_s

    raise StillExceeded, "The API still reported the quota as exceeded after #{waited.round} s " \
                         "of retries: #{error.message}"
  end

  # HTTP 456 itself, or as the cause of an example document import that created no job.
  def quota_exceeded?(error)
    return true if error.is_a?(DeepL::Exceptions::QuotaExceeded)

    error.is_a?(DeepL::Exceptions::ExampleDocumentJobError) && error.job_id.nil? &&
      error.cause.is_a?(DeepL::Exceptions::QuotaExceeded)
  end

  # Lists all pages first, as deleting while paging would shift the pages.
  def delete_stale(list_page)
    pages = (0...20).lazy.map { |page| list_page.call(page) }.take_while(&:any?).to_a
    pages.flatten.select { |item| stale?(item.name, item.creation_time) }.each do |item|
      yield item
    rescue DeepL::Exceptions::NotFound
      nil # Another run deleted it first.
    end
  end

  def run_quietly
    yield
  rescue StandardError => e
    warn("Cleanup of stale test resources failed: #{e.class}: #{e.message}")
  end
end

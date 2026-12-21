# Copyright 2018 Daniel Herzog
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  # The configuration and HTTP connections of one DeepL::Client or DeepL::AdminClient.
  # @api private
  class API
    attr_reader :configuration, :http_client_options

    def initialize(configuration, http_client_options = nil)
      @configuration = configuration
      @http_client_options = http_client_options
      @http_clients = {}
      @http_clients_lock = Mutex.new
      http_client # Builds the first connection, so that invalid options raise here.
    end

    # The connection of the calling thread. Net::HTTP is not thread-safe, so each
    # thread gets its own; the connections of finished threads are closed and dropped.
    #
    # @return [Net::HTTP]
    def http_client
      thread = Thread.current
      @http_clients_lock.synchronize do
        @http_clients[thread] ||= begin
          drop_finished_threads
          build_http_client
        end
      end
    end

    private

    def build_http_client
      if http_client_options
        Utils::HTTPClientBuilder.build(configuration.host, http_client_options)
      else
        default_http_client(configuration.host)
      end
    end

    def drop_finished_threads
      @http_clients.delete_if do |thread, client|
        next false if thread.alive?

        begin
          client.finish if client.started?
        rescue IOError, SystemCallError, OpenSSL::SSL::SSLError
          nil
        end
        true
      end
    end

    # Without explicit options Net::HTTP applies the proxy from the environment (+http_proxy+).
    def default_http_client(host)
      uri = URI(host)
      client = Net::HTTP.new(uri.host, uri.port)
      client.use_ssl = uri.scheme == 'https'
      Utils::HTTPClientBuilder.disable_lenient_defaults(client)
    end
  end
end

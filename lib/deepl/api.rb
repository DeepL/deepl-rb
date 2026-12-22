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

    # The connection of the calling thread. Net::HTTP is not thread-safe, so each thread gets its
    # own; those of finished threads are dropped. No socket stays open between requests: each
    # request closes its connection (Net::HTTP#start with a block).
    #
    # @return [Net::HTTP]
    def http_client
      @http_clients_lock.synchronize do
        @http_clients.select! { |thread, _| thread.alive? }
        @http_clients[Thread.current] ||= build_http_client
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

    # Without explicit options Net::HTTP applies the proxy from the environment (+http_proxy+).
    def default_http_client(host)
      uri = URI(host)
      client = Net::HTTP.new(uri.host, uri.port)
      client.use_ssl = uri.scheme == 'https'
      Utils::HTTPClientBuilder.disable_lenient_defaults(client)
    end
  end
end

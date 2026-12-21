# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

require_relative 'offline_helper'

describe DeepL::Client do
  # The operations are added to DeepL::Client separately; until then the client's connection is
  # exercised with the usage request.
  def usage(client)
    DeepL::Requests::Usage.new(client.send(:api)).request
  end

  def stub_usage(base = OfflineHelper::HOST, headers: {})
    stub = stub_request(:get, "#{base}/v2/usage")
    stub = stub.with(headers: headers) unless headers.empty?
    stub.to_return(usage_reply)
  end

  describe '#initialize' do
    it 'sends the trimmed auth key to the Pro server' do
      stub_usage(headers: { 'Authorization' => 'DeepL-Auth-Key abc' })

      usage(described_class.new("  abc \n"))
    end

    it 'sends a Free key to the Free server' do
      stub_usage('https://api-free.deepl.com',
                 headers: { 'Authorization' => 'DeepL-Auth-Key a:fx' })

      usage(described_class.new('a:fx'))
    end

    it 'keeps the path prefix of the server URL' do
      stub_usage('http://localhost:3000/proxy')

      usage(described_class.new('abc', server_url: 'http://localhost:3000/proxy'))
    end

    it 'drops a trailing slash of the server URL' do
      stub_usage('http://localhost:3000')
      stub_usage('http://localhost:3000/proxy')

      usage(described_class.new('abc', server_url: 'http://localhost:3000/'))
      usage(described_class.new('abc', server_url: 'http://localhost:3000/proxy/'))
    end

    it 'rejects a server URL that is not an absolute http or https URL with a host' do
      ['localhost:3000', 'http://', 'ftp://x.test', 'http://exa mple.test', ''].each do |url|
        expect { described_class.new('abc', server_url: url) }
          .to raise_error(ArgumentError, /server_url/)
      end
      expect { described_class.new('abc', server_url: 'ftp://user:secret@host') }
        .to raise_error(ArgumentError) { |e| expect(e.message).not_to include('secret') }
    end

    it 'reads no environment variables' do
      env = ENV.to_h.slice('DEEPL_AUTH_KEY', 'DEEPL_SERVER_URL')
      ENV['DEEPL_SERVER_URL'] = 'http://environment.example.test'
      stub_usage(headers: { 'Authorization' => 'DeepL-Auth-Key abc' })

      usage(described_class.new('abc'))
    ensure
      ENV.delete('DEEPL_SERVER_URL')
      ENV.update(env)
    end

    it 'rejects an empty or blank auth key' do
      ['', "  \t", nil].each do |key|
        expect { described_class.new(key) }.to raise_error(ArgumentError, /auth_key/)
      end
    end

    it 'does not show the auth key in inspect' do
      expect(described_class.new('secret-key').inspect).not_to include('secret-key')
    end

    it 'does not expose its connection or configuration' do
      client = described_class.new('abc')

      expect(client).not_to respond_to(:api)
      expect(client).not_to respond_to(:configuration)
    end
  end

  describe 'headers' do
    it 'lets the headers replace the Authorization header' do
      stub_usage(headers: { 'Authorization' => 'DeepL-Auth-Key other', 'X-Custom' => 'v' })

      usage(described_class.new('abc', headers: { 'X-Custom' => 'v',
                                                  'authorization' => 'DeepL-Auth-Key other' }))
    end

    it 'replaces the User-Agent with the one in headers' do
      stub_usage(headers: { 'User-Agent' => 'my-agent/1' })

      usage(described_class.new('abc', headers: { 'user-agent' => 'my-agent/1' }))
    end

    it 'adds the app info to the User-Agent' do
      stub_usage(headers: { 'User-Agent' => %r{\Adeepl-ruby/[^ ]+ my-app/1\.2\z} })

      usage(described_class.new('abc', send_platform_info: false,
                                       app_info: { app_name: 'my-app', app_version: '1.2' }))
    end

    it 'adds the platform info to the User-Agent with send_platform_info nil' do
      stub_usage(headers: { 'User-Agent' => %r{\Adeepl-ruby/[^ ]+ \(.+\) ruby/} })

      usage(described_class.new('abc', send_platform_info: nil))
    end

    it 'never mixes the options of two clients' do
      stub_usage(headers: { 'Authorization' => 'DeepL-Auth-Key one', 'X-Client' => '1' })
      stub_usage('http://localhost:3000',
                 headers: { 'Authorization' => 'DeepL-Auth-Key two', 'X-Client' => '2' })

      usage(described_class.new('one', headers: { 'X-Client' => '1' }))
      usage(described_class.new('two', server_url: 'http://localhost:3000',
                                       headers: { 'X-Client' => '2' }))
    end
  end

  describe 'max_retries' do
    it 'retries as often as configured' do
      stub = stub_request(:get, url('/v2/usage')).to_return(reply({}, 429), usage_reply)

      usage(described_class.new('abc', max_retries: 1))
      expect(stub).to have_been_requested.twice
    end

    it 'does not retry with max_retries 0' do
      stub = stub_request(:get, url('/v2/usage')).to_return(reply({}, 503))

      client = described_class.new('abc', max_retries: 0)
      expect { usage(client) }.to raise_error(DeepL::Exceptions::ServerError)
      expect(stub).to have_been_requested.once
    end

    it 'retries with max_retries nil as with the default' do
      stub = stub_request(:get, url('/v2/usage')).to_return(reply({}, 429), usage_reply)

      usage(described_class.new('abc', max_retries: nil))
      expect(stub).to have_been_requested.twice
    end
  end

  describe 'timeout' do
    it 'applies the timeout to each attempt' do
      stub_usage
      client = described_class.new('abc', timeout: 3)

      usage(client)

      http = client.send(:api).http_client
      expect([http.open_timeout, http.read_timeout, http.write_timeout]).to eq([3.0, 3.0, 3.0])
    end

    it 'defaults to 10 seconds and keeps the timeouts of the HTTP client options' do
      stub_usage
      options = DeepL::HTTPClientOptions.new({}, nil, read_timeout: 7)
      client = described_class.new('abc', http_client_options: options)

      usage(client)

      http = client.send(:api).http_client
      expect([http.open_timeout, http.read_timeout, http.write_timeout]).to eq([10.0, 7, 10.0])
    end

    it 'uses the 10-second default for timeout nil' do
      stub_usage
      client = described_class.new('abc', timeout: nil)

      usage(client)

      http = client.send(:api).http_client
      expect([http.open_timeout, http.read_timeout, http.write_timeout]).to eq([10.0, 10.0, 10.0])
    end
  end

  describe 'concurrent requests' do
    # Net::HTTP is not thread-safe: the connection raises if two threads use it at the same time.
    def exclusive_use(http)
      lock = Mutex.new
      original = http.method(:request)
      http.define_singleton_method(:request) do |*args, &block|
        raise 'Net::HTTP used by two threads at once' unless lock.try_lock

        original.call(*args, &block)
      ensure
        lock.unlock if lock.owned?
      end
      http
    end

    it 'completes concurrent requests from several threads on one client' do # rubocop:disable RSpec/ExampleLength
      allow(Net::HTTP).to(receive(:new).and_wrap_original do |new, *args|
        exclusive_use(new.call(*args))
      end)
      stub_request(:post, 'https://api.deepl.com/v2/translate')
        .to_return(lambda { |_|
          sleep(0.01)
          { status: 200, body: { translations: [{ text: 'Bonjour' }] }.to_json }
        })
      client = described_class.new('abc', max_retries: 0)

      results = Array.new(20) do |i|
        Thread.new do
          Thread.current.report_on_exception = false
          client.translate_text("Hello #{i}", nil, 'FR').text
        end
      end.map(&:value)

      expect(results).to eq(['Bonjour'] * 20)
    end
  end

  describe 'proxy' do
    def http_client(**options)
      described_class.new('abc', **options).send(:api).http_client
    end

    it 'accepts a proxy URL with credentials' do
      expect(http_client(proxy: 'http://us%40r:p%3Ass@proxy.example.test:3128'))
        .to have_attributes(proxy_address: 'proxy.example.test', proxy_port: 3128,
                            proxy_user: 'us@r', proxy_pass: 'p:ss')
    end

    it 'accepts a URI and a symbol-keyed proxy hash' do
      expect(http_client(proxy: URI('http://proxy.example.test:3128')))
        .to have_attributes(proxy_address: 'proxy.example.test', proxy_port: 3128)
      expect(http_client(proxy: { proxy_addr: 'proxy.example.test', proxy_port: 3128 }))
        .to have_attributes(proxy_address: 'proxy.example.test', proxy_port: 3128)
    end

    it 'rejects a proxy hash without proxy_addr and proxy_port' do
      expect { described_class.new('abc', proxy: { host: 'proxy.example.test' }) }
        .to raise_error(ArgumentError, /proxy/)
    end

    it 'rejects a proxy URL or hash with an empty host' do
      ['http://', 'http://:8080', 'http://u:secret@:8080', URI('http://:8080'),
       { proxy_addr: '', proxy_port: 3128 },
       { 'proxy_addr' => ' ', 'proxy_port' => 3128 }].each do |proxy|
        expect { described_class.new('abc', proxy: proxy) }
          .to(raise_error(ArgumentError, /proxy/) do |e|
            expect(e.full_message).not_to include('secret')
          end)
      end
    end

    it 'combines the proxy URL with the other HTTP client options' do
      options = DeepL::HTTPClientOptions.new({}, nil, enable_ssl_verification: false)

      expect(http_client(proxy: 'http://proxy.example.test:3128', http_client_options: options))
        .to have_attributes(proxy_address: 'proxy.example.test',
                            verify_mode: OpenSSL::SSL::VERIFY_NONE)
    end

    it 'rejects a proxy in both proxy: and http_client_options:' do
      options = DeepL::HTTPClientOptions.new('http://other.example.test:1')

      expect { http_client(proxy: 'http://proxy.example.test:3128', http_client_options: options) }
        .to raise_error(ArgumentError, /proxy/)
    end

    it 'does not show the proxy credentials in inspect' do
      client = described_class.new('abc', proxy: 'http://u:secret@proxy.test:3128')

      expect(client.inspect).not_to include('secret')
      expect(client.send(:api).inspect).not_to include('secret')
      expect(client.send(:api).http_client_options.inspect).to include('proxy.test:3128')
    end

    it 'does not show the proxy credentials in the error for an invalid proxy URL' do
      ['u:secret@proxy.test:3128', 'http://u:secret@proxy test:3128'].each do |proxy|
        expect { described_class.new('abc', proxy: proxy) }
          .to raise_error(ArgumentError) { |e| expect(e.full_message).not_to include('secret') }
      end
    end

    it 'rejects a proxy URL whose scheme is not http or https' do
      ['socks5://u:secret@proxy.example.test:1080', 'ftp://proxy.example.test:21',
       '//proxy.example.test:3128', '//u:secret@proxy.example.test:3128',
       URI('socks5://proxy.example.test:1080')].each do |proxy|
        expect { described_class.new('abc', proxy: proxy) }
          .to(raise_error(ArgumentError, /proxy/) do |e|
            expect(e.full_message).not_to include('secret')
          end)
      end
      expect(DeepL::HTTPClientOptions.redact_proxy('//u:secret@host:1')).not_to include('secret')
    end

    it 'connects to an https proxy over TLS where Net::HTTP supports it, else rejects it' do # rubocop:disable RSpec/ExampleLength
      arguments = []
      allow(Net::HTTP).to(receive(:new).and_wrap_original do |new, *args|
        new.call(*args).tap { arguments << args }
      end)
      create = -> { described_class.new('abc', proxy: 'https://proxy.example.test:3128') }
      # Net::HTTP.new takes p_use_ssl from net-http 0.5.0 (Ruby 3.4).
      unless Net::HTTP.method_defined?(:proxy_use_ssl=)
        next expect(&create).to raise_error(ArgumentError, /net-http/)
      end

      create.call
      expect(arguments)
        .to eq([['api.deepl.com', 443, 'proxy.example.test', 3128, nil, nil, nil, true]])
    end

    it 'rejects an https proxy for an http server URL' do
      # Below net-http 0.5.0 (Ruby 3.0-3.3) the net-http version check raises first.
      message = Net::HTTP.method_defined?(:proxy_use_ssl=) ? /https server URL/ : /net-http/
      expect do
        described_class.new('abc', server_url: 'http://localhost:3000',
                                   proxy: 'https://proxy.example.test:3128')
      end.to raise_error(ArgumentError, message)
    end
  end

  describe '.free_account_auth_key?' do
    it 'detects Free keys' do
      expect(%w[a:fx a].map { |key| described_class.free_account_auth_key?(key) })
        .to eq([true, false])
      expect(described_class.free_account_auth_key?(nil)).to be(false)
    end
  end

  describe '#translate_text' do
    let(:client) { described_class.new(OfflineHelper::AUTH_KEY) }

    def stub_translate(body, translations)
      stub_request(:post, url('/v2/translate'))
        .with(body: body, headers: json_headers)
        .to_return(reply(translations: translations))
    end

    it 'sends the text, the options and show_billed_characters and returns one result' do
      stub_translate({ text: ['Hello'], target_lang: 'DE', show_billed_characters: true,
                       formality: 'less', glossary_id: 'g-1', split_sentences: '0' },
                     [{ text: 'Hallo', billed_characters: 5 }])

      result = client.translate_text('Hello', nil, 'DE', formality: 'less', glossary: 'g-1',
                                                         split_sentences: false, context: nil)
      expect([result.class, result.text, result.billed_characters])
        .to eq([DeepL::Resources::Text, 'Hallo', 5])
    end

    it 'returns an array for a one-element array' do
      stub_translate({ text: ['Hello'], source_lang: 'EN', target_lang: 'DE',
                       show_billed_characters: true }, [{ text: 'Hallo' }])

      expect(client.translate_text(['Hello'], 'EN', 'DE').map(&:text)).to eq(['Hallo'])
    end
  end

  describe '#rephrase_text' do
    let(:client) { described_class.new(OfflineHelper::AUTH_KEY) }

    def stub_rephrase(body, improvements)
      stub_request(:post, url('/v2/write/rephrase'))
        .with(body: body, headers: json_headers)
        .to_return(reply(improvements: improvements))
    end

    it 'sends the writing style and tone keywords, no nil options, and returns one result' do
      stub_rephrase({ text: ['Hello'], target_lang: 'en-GB', writing_style: 'business',
                      tone: 'friendly' },
                    [{ text: 'Hi', detected_source_language: 'en', target_language: 'en-GB' }])

      result = client.rephrase_text('Hello', 'en-GB', writing_style: 'business',
                                                      tone: 'friendly',
                                                      extra_body_parameters: nil)
      expect([result.class, result.text, result.target_language])
        .to eq([DeepL::Resources::Text, 'Hi', 'en-GB'])
    end

    it 'applies extra_body_parameters last, replacing string or symbol keyed fields' do
      stub_rephrase({ text: ['Hello'], tone: 'confident', beta: true }, [{ text: 'Hi' }])

      client.rephrase_text('Hello', tone: 'friendly',
                                    extra_body_parameters: { 'tone' => 'confident', beta: true })
    end

    it 'returns an array for a one-element array' do
      stub_rephrase({ text: ['Hello'] }, [{ text: 'Hi' }])

      expect(client.rephrase_text(['Hello']).map(&:text)).to eq(['Hi'])
    end
  end

  describe '#correct_text' do
    let(:client) { described_class.new(OfflineHelper::AUTH_KEY) }

    it 'sends the text, the target language and the extra body parameters' do
      stub_request(:post, url('/v2/write/correct'))
        .with(body: { text: ['Helo'], target_lang: 'en-US', beta: 1 }, headers: json_headers)
        .to_return(reply(improvements: [{ text: 'Hello', target_language: 'en-US' }]))

      result = client.correct_text('Helo', 'en-US', extra_body_parameters: { beta: 1 })
      expect([result.text, result.target_language]).to eq(%w[Hello en-US])
    end

    it 'returns an array for a one-element array' do
      stub_request(:post, url('/v2/write/correct'))
        .to_return(reply(improvements: [{ text: 'Hello' }]))

      expect(client.correct_text(['Helo']).map(&:text)).to eq(['Hello'])
    end
  end
end

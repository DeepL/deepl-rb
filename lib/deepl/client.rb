# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  ##
  # Client for the DeepL API. Every client owns its configuration and HTTP connection: two
  # clients never share options, and nothing is read from environment variables.
  #
  #   client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'), app_info: { app_name: 'my-app',
  #                                                                         app_version: '1.2.3' })
  #
  # All methods may raise a +DeepL::Exceptions::Error+ or a subclass.
  class Client # rubocop:disable Metrics/ClassLength
    DEEPL_SERVER_URL = 'https://api.deepl.com'
    DEEPL_SERVER_URL_FREE = 'https://api-free.deepl.com'
    private_constant :DEEPL_SERVER_URL, :DEEPL_SERVER_URL_FREE

    ##
    # Returns true if +auth_key+ is a DeepL API Free key (it ends with +:fx+).
    #
    # @param [String, nil] auth_key Authentication key.
    # @return [Boolean]
    def self.free_account_auth_key?(auth_key)
      auth_key.to_s.strip.end_with?(':fx')
    end

    ##
    # A keyword argument given as +nil+ takes its default, like an omitted one.
    # @param [String] auth_key Authentication key, surrounding whitespace is removed.
    # @param [String, nil] server_url Base URL of the DeepL API, an absolute +http+ or +https+
    #   URL with a host; a port and a path prefix are kept, trailing slashes are removed.
    #   Defaults to +https://api-free.deepl.com+ for Free keys (ending in +:fx+), else
    #   +https://api.deepl.com+.
    # @param [Hash] headers HTTP headers sent with every DeepL API request (pre-signed storage
    #   URLs get only a +User-Agent+). A header of the same name in any casing replaces the
    #   library's, +Authorization+ and +User-Agent+ included, except the technical headers
    #   +Content-Type+, +Content-Length+, +Transfer-Encoding+ and +Host+.
    # @param [Integer, nil] max_retries Number of retries after the first attempt, for HTTP 429, any
    #   5xx and transient network failures (not TLS failures or malformed responses). Requests that
    #   create a resource (glossaries, spoken terms, style rule lists and custom instructions, style
    #   profiles, document uploads, translation memory import and export jobs) are retried only
    #   after HTTP 429 and transient network failures while connecting, such as DNS resolution
    #   errors, refused connections, unreachable hosts or networks, connection timeouts and resets
    #   during the TLS or proxy handshake, when the request was not processed.
    # @param [Numeric, nil] timeout Timeout of each attempt in seconds, applied to opening the
    #   connection, reading and writing. A longer backoff interval takes precedence.
    # @param [String, URI, Hash, nil] proxy Proxy URL (+http+ or +https+ scheme) as a String or
    #   +URI+, e.g. +http://user:password@proxy.example:8080+, or a hash with +proxy_addr+ and
    #   +proxy_port+ (string or symbol keys, both required), which is a plain HTTP proxy. An
    #   +https+ proxy is connected to over TLS and needs net-http 0.5.0 or later (bundled from
    #   Ruby 3.4) and an +https+ server URL.
    # @param [Boolean, nil] send_platform_info Whether to add the OS and Ruby versions to the
    #   +User-Agent+.
    # @param [DeepL::AppInfo, Hash, nil] app_info Your application's +app_name+ and
    #   +app_version+, added to the +User-Agent+.
    # @param [DeepL::HTTPClientOptions, nil] http_client_options Proxy, certificate, SSL
    #   verification and per-phase timeouts. Its timeouts take precedence over +timeout+.
    # @param [Logger, nil] logger Logger for requests and retries.
    # @raise [ArgumentError] If +auth_key+ is empty, +server_url+ is not an absolute +http+ or
    #   +https+ URL with a host, or +proxy+ is not a valid proxy URL, +URI+ or proxy hash (an empty
    #   host or blank +proxy_addr+ is not valid), has a proxy URL scheme other than +http+ or
    #   +https+, or is an +https+ proxy that cannot be used (see +proxy+).
    def initialize(auth_key, server_url: nil, headers: {}, max_retries: 5, timeout: 10, # rubocop:disable Metrics/ParameterLists
                   proxy: nil, send_platform_info: true, app_info: nil, http_client_options: nil,
                   logger: nil)
      free = self.class.free_account_auth_key?(auth_key)
      default_server_url = free ? DEEPL_SERVER_URL_FREE : DEEPL_SERVER_URL
      @api = Utils::ClientBuilder.build_api(
        auth_key, key_name: 'auth_key', server_url: server_url,
                  default_server_url: default_server_url, headers: headers,
                  max_retries: max_retries, timeout: timeout, proxy: proxy,
                  send_platform_info: send_platform_info, app_info: app_info,
                  http_client_options: http_client_options, logger: logger
      )
    end

    ##
    # Translates +text+ from +source_lang+ into +target_lang+. Always requests the billed
    # characters; options set to +nil+ are not sent.
    #
    # @param [String, Array<String>] text Text or texts to translate.
    # @param [String, nil] source_lang Source language, +nil+ to detect it.
    # @param [String] target_lang Target language.
    # @param [Hash] options Translation options. Any other option raises ArgumentError before a
    #   request is sent:
    #   * +:customizations+ - A DeepL::TranslationCustomizations: glossaries, style rule,
    #     custom instructions, translation memories, example documents and +on_no_match+. Only
    #     its set fields are sent. Cannot be combined with +:glossary+, +:glossary_ids+,
    #     +:style_rule+, +:style_profile+, +:translation_memory+, +:translation_memory_threshold+
    #     or +:custom_instructions+.
    #   * +:glossary+ - Deprecated, use +:customizations+ instead. A glossary ID,
    #     `DeepL::Resources::Glossary` or `DeepL::Resources::MultilingualGlossary`, sent as
    #     +glossary_id+.
    #   * +:glossary_ids+ - Deprecated, use +:customizations+ instead. Up to 5 glossaries (IDs or
    #     objects). Cannot be combined with +:glossary+. Without +source_lang+, the API detects it.
    #   * +:style_profile+ - An ID or the style profile object. +nil+ leaves it unset.
    #   * +:style_rule+, +:translation_memory+ - Deprecated, use +:customizations+ instead. An ID
    #     or the resource object. +nil+ leaves it unset.
    #   * +:split_sentences+ - +true+/+false+ are sent as +'1'+/+'0'+.
    #   * +:custom_instructions+ - Deprecated, use +:customizations+ instead. An array of
    #     instructions; a string is one instruction.
    #   * +:extra_body_parameters+ - A hash added to the request body last; replaces fields of
    #     the same name.
    #   * +:formality+, +:context+, +:tag_handling+, +:tag_handling_version+, +:model_type+,
    #     +:preserve_formatting+, +:outline_detection+, +:splitting_tags+, +:non_splitting_tags+,
    #     +:ignore_tags+ - Sent unchanged.
    #   * +:translation_memory_threshold+ - Deprecated, use +:customizations+ instead. Integer
    #     0-100. Requires +:translation_memory+.
    #   * +:show_translation_memory_matches+ - +true+ returns the translation memory segments used
    #     for each text in its +customizations.translation_memory_matches+. The request needs a
    #     translation memory (also through +:customizations+ or +:style_profile+), otherwise the
    #     API rejects it. Can be combined with +:customizations+.
    # @return [DeepL::Resources::Text, Array<DeepL::Resources::Text>] One result for a string,
    #   an array for an array (also for a one-element array).
    # @raise [DeepL::Exceptions::CustomizationsConflictError] If +:customizations+ is combined
    #   with one of the options it cannot be combined with; nothing is sent.
    # @raise [ArgumentError] If +text+ is empty or contains an empty string, +target_lang+ or a
    #   given +source_lang+ is empty, an option is unknown, the glossary options are combined or
    #   more than 5 are given, +:glossary+, +:style_rule+, +:style_profile+, +:translation_memory+
    #   or an entry of +:glossary_ids+ is an empty ID or a resource object without its ID (also
    #   inside +:customizations+, as is an entry of its +example_document_ids+), or
    #   +:translation_memory_threshold+ is set without +:translation_memory+ or is not from 0 to
    #   100; nothing is sent.
    def translate_text(text, source_lang, target_lang, **options)
      Requests::Translate.new(api, text, source_lang, target_lang, options).request
    end

    ##
    # Translates the document at +input_path+ and writes the result to +output_path+: uploads
    # it, waits until the translation is done and downloads it.
    #
    # The upload is retried only after failures that show the request was not processed (HTTP 429
    # and transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second document.
    #
    # @param [String] input_path Path of the document to translate.
    # @param [String] output_path Path to write the translated document to. Must not exist.
    # @param [String, nil] source_lang Source language, +nil+ to detect it.
    # @param [String] target_lang Target language.
    # @param [Numeric, nil] timeout_s Maximum time in seconds to wait for the translation after
    #   the upload, +nil+ to wait until it is done.
    # @param [Hash] options The options of #translate_document_upload, including +:filename+.
    # @return [DeepL::Resources::DocumentTranslationStatus] The final status, +done+.
    # @raise [ArgumentError] If +input_path+ does not exist; nothing is uploaded.
    # @raise [DeepL::Exceptions::DocumentTranslationError] For any other failure: an existing
    #   +output_path+ (the file is kept) or one whose directory is missing or not writable, both
    #   checked before the upload; an argument error of #translate_document_upload, such as an
    #   unknown option, raised before anything is sent; a failed translation or an expired
    #   +timeout_s+. Its +document_handle+ is set once the upload succeeded, so the
    #   document can still be queried and downloaded. +http_status_code+ and +should_retry?+ are
    #   those of the DeepL error that caused it, if any.
    def translate_document(input_path, output_path, source_lang, target_lang, timeout_s: nil, # rubocop:disable Metrics/MethodLength
                           **options)
      raise ArgumentError, "Input file does not exist: #{input_path}" unless File.exist?(input_path)

      check_document_output_path(output_path)
      handle = nil
      begin
        handle = translate_document_upload(input_path, source_lang, target_lang, **options)
        status = translate_document_wait_until_done(handle, timeout_s: timeout_s)
        translate_document_download(handle, output_path)
        status
      rescue StandardError => e
        FileUtils.rm_f(output_path)
        raise Exceptions::DocumentTranslationError.new(
          "Error occurred during document translation: #{e.message}", handle, e
        )
      end
    end

    ##
    # Uploads the document at +input_path+ for translation. Options set to +nil+ are not sent.
    #
    # The upload is retried only after failures that show the request was not processed (HTTP 429
    # and transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second document.
    #
    # @param [String] input_path Path of the document to translate.
    # @param [String, nil] source_lang Source language, +nil+ to detect it.
    # @param [String] target_lang Target language.
    # @param [Hash] options Document translation options. Any other option raises ArgumentError
    #   before a request is sent:
    #   * +:filename+ - File name sent with the upload, including its extension. Defaults to the
    #     base name of +input_path+.
    #   * +:formality+, +:output_format+ - Sent unchanged.
    #   * +:enable_watermark+ - +true+ or +false+.
    #   * +:glossary+ - A glossary ID, `DeepL::Resources::Glossary` or
    #     `DeepL::Resources::MultilingualGlossary`, sent as +glossary_id+. Requires +source_lang+.
    #   * +:glossary_ids+ - Up to 5 glossaries (IDs or objects). Requires +source_lang+ and
    #     cannot be combined with +:glossary+.
    #   * +:style_rule+, +:style_profile+, +:translation_memory+ - An ID or the resource object.
    #     +nil+ leaves it unset. +:style_profile+ cannot be combined with +:glossary+,
    #     +:glossary_ids+, +:style_rule+, +:translation_memory+, +:translation_memory_ids+,
    #     +:translation_memory_threshold+ or +:custom_instructions+; the API rejects such requests.
    #   * +:translation_memory_ids+ - Up to 5 translation memories (IDs or
    #     `DeepL::Resources::TranslationMemory` objects), sent as one comma-separated field. Each
    #     segment is compared against all of them and the best match is applied; the order sets no
    #     priority. The API leaves out translation memories it cannot use, without an error.
    #     Cannot be combined with +:translation_memory+. An empty list is not sent.
    #   * +:translation_memory_threshold+ - Integer 0-100, applied to every translation memory.
    #     Requires +:translation_memory+ or a non-empty +:translation_memory_ids+.
    #   * +:custom_instructions+ - Up to 10 instructions (strings) of at most 300 characters each,
    #     sent as one field holding a JSON array; a string is sent as one instruction. An empty
    #     list is not sent.
    #   * +:extra_body_parameters+ - A hash added to the form last; replaces fields of the same
    #     name. A +nil+ value removes the field, the library's own field of that name included.
    # @return [DeepL::Resources::DocumentHandle] Handle of the uploaded document.
    # @raise [ArgumentError] If +input_path+ does not exist, +target_lang+ or a given +source_lang+
    #   is empty, an option is unknown, +:glossary+ or +:glossary_ids+ is set without +source_lang+,
    #   the glossary options are combined or more than 5 are given, +:glossary+, +:style_rule+,
    #   +:style_profile+, +:translation_memory+ or an entry of +:glossary_ids+ or
    #   +:translation_memory_ids+ is an empty ID or a resource object without its ID, or
    #   +:translation_memory_threshold+ is set without +:translation_memory+ or
    #   +:translation_memory_ids+ or is not from 0 to 100; nothing is uploaded. The limits on
    #   +:translation_memory_ids+ and +:custom_instructions+ and the combinations the API rejects
    #   are not checked: the API rejects them with HTTP 400, raised as
    #   `DeepL::Exceptions::BadRequest`.
    # @raise [SystemCallError] If +input_path+ cannot be read, e.g. +Errno::EISDIR+ for a directory
    #   or +Errno::EACCES+; nothing is uploaded.
    def translate_document_upload(input_path, source_lang, target_lang, **options)
      raise ArgumentError, "Input file does not exist: #{input_path}" unless File.exist?(input_path)
      raise Errno::EISDIR, input_path if File.directory?(input_path)

      filename = options.delete(:filename)
      Requests::Document::Upload.new(api, input_path, source_lang, target_lang, filename,
                                     options).request
    end

    ##
    # Queries the status of a document translation once.
    #
    # @param [DeepL::Resources::DocumentHandle] handle Handle returned by the upload.
    # @return [DeepL::Resources::DocumentTranslationStatus]
    def translate_document_get_status(handle)
      Requests::Document::GetStatus.new(api, handle.document_id, handle.document_key).request
    end

    ##
    # Polls the status of a document translation every 5 seconds until it is done.
    #
    # @param [DeepL::Resources::DocumentHandle] handle Handle returned by the upload.
    # @param [Numeric, nil] timeout_s Maximum time to wait in seconds, +nil+ to wait until the
    #   translation is done or failed.
    # @return [DeepL::Resources::DocumentTranslationStatus] The final status, +done+.
    # @raise [DeepL::Exceptions::Error] If the translation fails (with the API's error message)
    #   or +timeout_s+ expires.
    def translate_document_wait_until_done(handle, timeout_s: nil)
      Utils::DocumentPoller.wait_until_done(api, handle, timeout_s: timeout_s)
    end

    ##
    # Downloads the translated document to +output_path+.
    #
    # @param [DeepL::Resources::DocumentHandle] handle Handle returned by the upload.
    # @param [String] output_path Path to write the translated document to. Must not exist.
    # @return [nil]
    # @raise [SystemCallError] Before the request: +Errno::EEXIST+ if +output_path+ exists,
    #   +Errno::ENOENT+ if its directory does not exist, +Errno::EACCES+ if the directory is not
    #   writable.
    # @raise [DeepL::Exceptions::DocumentNotReadyError] If the translation is not done yet.
    def translate_document_download(handle, output_path)
      Utils::OutputPath.check!(output_path)
      Requests::Document::Download.new(api, handle.document_id, handle.document_key,
                                       output_path).request
      nil
    end

    ##
    # Rephrases +text+, optionally into another variant or language and with a writing style
    # or tone. Options set to +nil+ are not sent.
    #
    # @param [String, Array<String>] text Text or texts to rephrase.
    # @param [String, nil] target_lang Target language, +nil+ to keep the language of the text.
    # @param [String, nil] writing_style Writing style, see +DeepL::Constants::WritingStyle+.
    #   Cannot be combined with +tone+.
    # @param [String, nil] tone Tone, see +DeepL::Constants::Tone+.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last;
    #   replaces fields of the same name. Any other option raises ArgumentError.
    # @return [DeepL::Resources::Text, Array<DeepL::Resources::Text>] One result for a string,
    #   an array for an array (also for a one-element array).
    # @raise [ArgumentError] If +text+ is empty or contains an empty string, +target_lang+ is an
    #   empty string, or an option is unknown; nothing is sent.
    # @raise [DeepL::Exceptions::Error] If the response has fewer improvements than texts.
    def rephrase_text(text, target_lang = nil, writing_style: nil, tone: nil, **options)
      Requests::Rephrase.new(api, text, target_lang, writing_style, tone, options).request
    end

    ##
    # Corrects the grammar, spelling and punctuation of +text+. Options set to +nil+ are not
    # sent.
    #
    # @param [String, Array<String>] text Text or texts to correct.
    # @param [String, nil] target_lang Target language, +nil+ to keep the language of the text.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last;
    #   replaces fields of the same name. Any other option raises ArgumentError.
    # @return [DeepL::Resources::Text, Array<DeepL::Resources::Text>] One result for a string,
    #   an array for an array (also for a one-element array).
    # @raise [ArgumentError] If +text+ is empty or contains an empty string, or +target_lang+ is
    #   an empty string; nothing is sent.
    # @raise [DeepL::Exceptions::Error] If the response has fewer improvements than texts.
    def correct_text(text, target_lang = nil, **options)
      Requests::Correct.new(api, text, target_lang, options).request
    end

    ##
    # Retrieves the languages that can be translated from, with upper-case codes (+EN+, +DE+).
    #
    # @return [Array<DeepL::Resources::Language>] The source languages;
    #   +supports_formality?+ is +nil+ for each.
    def get_source_languages # rubocop:disable Naming/AccessorMethodName
      Requests::Languages.new(api, :source).request
    end

    ##
    # Retrieves the languages that can be translated into, with upper-case codes (+EN-GB+, +DE+).
    #
    # @return [Array<DeepL::Resources::Language>] The target languages, each with
    #   +supports_formality?+ set to +true+ or +false+.
    def get_target_languages # rubocop:disable Naming/AccessorMethodName
      Requests::Languages.new(api, :target).request
    end

    ##
    # Retrieves the resources supported by the DeepL API with their features, and whether each
    # feature requires support from the source and/or target language.
    #
    # @return [Array<DeepL::Resources::LanguageResource>] One entry per resource.
    def get_language_resources # rubocop:disable Naming/AccessorMethodName
      Requests::LanguageResources.new(api).request
    end

    ##
    # Retrieves the languages supported by +resource+, each with its per-feature support. The
    # language codes are returned as the API sends them.
    #
    # @param [String, Symbol] resource Resource to query, see
    #   +DeepL::Constants::LanguageResourceName+. Other values are sent unchanged.
    # @param [String, Array<String>, nil] include Also return beta languages and features or
    #   features relying on third-party providers, see +DeepL::Constants::LanguageInclude+. Sent
    #   as one +include+ query parameter per value; +nil+ sends none, which returns stable
    #   languages and features only.
    # @return [Array<DeepL::Resources::LanguageSupport>] The supported languages.
    # @raise [ArgumentError] If +resource+ is empty.
    def get_languages_for_resource(resource, include: nil)
      Requests::LanguagesForResource.new(api, resource, { include: include }.compact).request
    end

    ##
    # Retrieves the usage and limits of the account and, for API Pro, of this API key.
    #
    # @return [DeepL::Resources::Usage] Usage per type; a type absent from the response is +nil+.
    def get_usage # rubocop:disable Naming/AccessorMethodName
      Requests::Usage.new(api).request
    end

    ##
    # Creates a v2 glossary for one language pair. Glossaries are not regional, so a regional
    # variant is sent as its base language (+EN-GB+ as +EN+).
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second glossary.
    #
    # @param [String] name Name of the glossary.
    # @param [String] source_lang Source language.
    # @param [String] target_lang Target language.
    # @param [Hash, Array<Array(String, String)>, String] entries Source term to target term, as a
    #   hash, source/target pairs or a TSV string. Sent as TSV.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::Glossary] The created glossary.
    # @raise [ArgumentError] If +name+ or +entries+ is empty.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping surrounding whitespace or contains a control character, a TSV line is not exactly
    #   two terms, or a source term appears twice.
    def create_glossary(name, source_lang, target_lang, entries, **options)
      raise ArgumentError, 'Glossary entries must not be empty' if entries.nil? || entries.empty?

      tsv = Utils::GlossaryEntries.to_tsv(entries)
      Requests::Glossary::Create.new(api, name, source_lang, target_lang, tsv, 'tsv',
                                     options).request
    end

    ##
    # Creates a v2 glossary from CSV content, for example a file downloaded from the DeepL
    # website.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second glossary.
    #
    # @param [String] name Name of the glossary.
    # @param [String] source_lang Source language.
    # @param [String] target_lang Target language.
    # @param [String, IO] csv CSV content, or an IO to read it from. Sent as given.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::Glossary] The created glossary.
    # @raise [ArgumentError] If +name+ is empty.
    def create_glossary_from_csv(name, source_lang, target_lang, csv, **options)
      csv = csv.read if csv.respond_to?(:read)

      Requests::Glossary::Create.new(api, name, source_lang, target_lang, csv, 'csv',
                                     options).request
    end

    ##
    # Lists all v2 glossaries.
    #
    # @return [Array<DeepL::Resources::Glossary>]
    def list_glossaries
      Requests::Glossary::List.new(api).request
    end

    ##
    # Retrieves a v2 glossary, without its entries.
    #
    # @param [String, DeepL::Resources::Glossary] glossary ID or glossary.
    # @return [DeepL::Resources::Glossary]
    # @raise [DeepL::Exceptions::NotFound] If the glossary does not exist.
    def get_glossary(glossary)
      Requests::Glossary::Find.new(api, glossary).request
    end

    ##
    # Retrieves the entries of a v2 glossary.
    #
    # @param [String, DeepL::Resources::Glossary] glossary ID or glossary.
    # @return [Hash{String => String}] Source term to target term.
    # @raise [DeepL::Exceptions::NotFound] If the glossary does not exist.
    def get_glossary_entries(glossary)
      Requests::Glossary::Entries.new(api, glossary).request
    end

    ##
    # Deletes a v2 glossary.
    #
    # @param [String, DeepL::Resources::Glossary] glossary ID or glossary.
    # @return [nil]
    # @raise [DeepL::Exceptions::NotFound] If the glossary does not exist.
    def delete_glossary(glossary)
      Requests::Glossary::Destroy.new(api, glossary).request
    end

    ##
    # Retrieves the language pairs supported by glossaries: every source language combined with
    # every other target language of +/v3/languages?resource=glossary+.
    #
    # @return [Array<DeepL::Resources::LanguagePair>]
    def get_glossary_languages # rubocop:disable Naming/AccessorMethodName
      Requests::Glossary::LanguagePairs.new(api).request
    end

    ##
    # Creates a multilingual glossary with one dictionary per language pair.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second glossary.
    #
    # @param [String] name Name of the glossary.
    # @param [Array<DeepL::Resources::MultilingualGlossaryDictionaryEntries, Hash>] dictionaries
    #   One entry per language pair. A hash needs the keys +:source_lang+, +:target_lang+ and
    #   +:entries+ (a hash, source/target pairs or a TSV string; +:entries_format+ +'csv'+ for a
    #   CSV string, which must not be empty or whitespace only and is otherwise sent as given).
    #   Entries other than a string are always sent as TSV.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The created glossary.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping surrounding whitespace or contains a control character, or a TSV line is not
    #   exactly two terms.
    # @raise [ArgumentError] If +name+ or +dictionaries+ is empty, a dictionary has no entries
    #   (including empty or whitespace-only CSV entries), or a +source_lang+ or +target_lang+ of a
    #   dictionary is nil or empty, before any request.
    def create_multilingual_glossary(name, dictionaries, **options)
      check_csv_entries!(dictionaries)
      Requests::MultilingualGlossary::Create.new(api, name, dictionaries, options).request
    end

    ##
    # Creates a multilingual glossary with one dictionary from CSV content.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second glossary.
    #
    # @param [String] name Name of the glossary.
    # @param [String] source_lang Source language of the dictionary.
    # @param [String] target_lang Target language of the dictionary.
    # @param [String, IO] csv CSV content, or an IO to read it from. Sent as given.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The created glossary.
    # @raise [ArgumentError] If +name+ is empty, or +source_lang+ or +target_lang+ is nil or empty,
    #   before any request.
    def create_multilingual_glossary_from_csv(name, source_lang, target_lang, csv, **options)
      dictionary = csv_dictionary(source_lang, target_lang, csv)
      Requests::MultilingualGlossary::Create.new(api, name, [dictionary], options).request
    end

    ##
    # Lists all multilingual glossaries.
    #
    # @return [Array<DeepL::Resources::MultilingualGlossary>]
    def list_multilingual_glossaries
      Requests::MultilingualGlossary::List.new(api).request
    end

    ##
    # Retrieves a multilingual glossary, without its entries.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @return [DeepL::Resources::MultilingualGlossary]
    # @raise [DeepL::Exceptions::NotFound] If the glossary does not exist.
    # @raise [ArgumentError] If the glossary ID is empty or the glossary has no ID, before any
    #   request.
    def get_multilingual_glossary(glossary)
      Requests::MultilingualGlossary::Find.new(api, glossary).request
    end

    ##
    # Renames a glossary and/or merges entries into its dictionaries. Arguments left +nil+ are
    # not sent; without any, an empty object is sent.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String, nil] name New name.
    # @param [Array<DeepL::Resources::MultilingualGlossaryDictionaryEntries, Hash>, nil]
    #   dictionaries Entries to merge into the dictionary of each language pair; a new language
    #   pair adds a dictionary.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The updated glossary.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping or contains a control character.
    # @raise [ArgumentError] If the glossary ID or the entries of a dictionary are empty (CSV
    #   entries also if whitespace only), a +source_lang+ or +target_lang+ of a dictionary is nil or
    #   empty, or the glossary has no ID, before any request.
    def update_multilingual_glossary(glossary, name: nil, dictionaries: nil, **options)
      check_csv_entries!(dictionaries) unless dictionaries.nil?
      Requests::MultilingualGlossary::Update.new(api, glossary, name, dictionaries,
                                                 options).request
    end

    ##
    # Renames a multilingual glossary.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String] name New name.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The updated glossary.
    # @raise [ArgumentError] If +name+ or the glossary ID is empty, or the glossary has no ID,
    #   before any request.
    def update_multilingual_glossary_name(glossary, name, **options)
      raise ArgumentError, 'Glossary name must not be empty' if name.to_s.empty?

      Requests::MultilingualGlossary::Update.new(api, glossary, name, nil, options).request
    end

    ##
    # Merges entries into the dictionary of one language pair, or adds the dictionary if the
    # language pair is new.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [DeepL::Resources::MultilingualGlossaryDictionaryEntries, Hash] dictionary The
    #   language pair and its entries, see #create_multilingual_glossary.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The updated glossary.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping or contains a control character.
    # @raise [ArgumentError] If the glossary ID or the entries are empty (CSV entries also if
    #   whitespace only), a +source_lang+ or +target_lang+ of a dictionary is nil or empty, or the
    #   glossary has no ID, before any request.
    def update_multilingual_glossary_dictionary(glossary, dictionary, **options)
      check_csv_entries!([dictionary])
      Requests::MultilingualGlossary::Update.new(api, glossary, nil, [dictionary],
                                                 options).request
    end

    ##
    # Merges CSV entries into the dictionary of one language pair, or adds the dictionary if
    # the language pair is new.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String] source_lang Source language of the dictionary.
    # @param [String] target_lang Target language of the dictionary.
    # @param [String, IO] csv CSV content, or an IO to read it from. Must not be empty or
    #   whitespace only; otherwise sent as given.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossary] The updated glossary.
    # @raise [ArgumentError] If the CSV content is empty or whitespace only, +source_lang+ or
    #   +target_lang+ is nil or empty, the glossary ID is empty or the glossary has no ID, before
    #   any request.
    def update_multilingual_glossary_dictionary_from_csv(glossary, source_lang, target_lang, csv,
                                                         **options)
      dictionary = non_empty_csv_dictionary(source_lang, target_lang, csv)
      Requests::MultilingualGlossary::Update.new(api, glossary, nil, [dictionary],
                                                 options).request
    end

    ##
    # Replaces the entries of the dictionary of one language pair, or adds the dictionary if
    # the language pair is new.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [DeepL::Resources::MultilingualGlossaryDictionaryEntries, Hash] dictionary The
    #   language pair and its entries, see #create_multilingual_glossary.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossaryDictionary] The replaced dictionary.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping or contains a control character.
    # @raise [ArgumentError] If the glossary ID or the entries are empty (CSV entries also if
    #   whitespace only), a +source_lang+ or +target_lang+ of a dictionary is nil or empty, or the
    #   glossary has no ID, before any request.
    def replace_multilingual_glossary_dictionary(glossary, dictionary, **options)
      check_csv_entries!([dictionary])
      Requests::MultilingualGlossary::ReplaceDictionary.new(api, glossary, dictionary,
                                                            options).request
    end

    ##
    # Replaces the entries of the dictionary of one language pair with CSV content.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String] source_lang Source language of the dictionary.
    # @param [String] target_lang Target language of the dictionary.
    # @param [String, IO] csv CSV content, or an IO to read it from. Must not be empty or
    #   whitespace only; otherwise sent as given.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::MultilingualGlossaryDictionary] The replaced dictionary.
    # @raise [ArgumentError] If the CSV content is empty or whitespace only, +source_lang+ or
    #   +target_lang+ is nil or empty, the glossary ID is empty or the glossary has no ID, before
    #   any request.
    def replace_multilingual_glossary_dictionary_from_csv(glossary, source_lang, target_lang, csv,
                                                          **options)
      dictionary = non_empty_csv_dictionary(source_lang, target_lang, csv)
      Requests::MultilingualGlossary::ReplaceDictionary.new(api, glossary, dictionary,
                                                            options).request
    end

    ##
    # Retrieves the entries of the dictionary of one language pair.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String] source_lang Source language of the dictionary.
    # @param [String] target_lang Target language of the dictionary.
    # @return [DeepL::Resources::MultilingualGlossaryDictionaryEntries] The entries as a hash
    #   of source term to target term.
    # @raise [DeepL::Exceptions::NotFound] If the glossary does not exist or has no dictionary
    #   for the language pair (HTTP 404), or if the API answers 200 with no entries for the pair
    #   (then without +response+ and with +http_status_code+ +nil+).
    # @raise [ArgumentError] If the glossary ID is empty, the glossary has no ID, or +source_lang+
    #   or +target_lang+ is nil or empty, before any request.
    def get_multilingual_glossary_dictionary_entries(glossary, source_lang, target_lang)
      Requests::MultilingualGlossary::Entries.new(api, glossary, source_lang, target_lang).request
    end

    ##
    # Deletes the dictionary of one language pair from a multilingual glossary.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @param [String] source_lang Source language of the dictionary.
    # @param [String] target_lang Target language of the dictionary.
    # @return [nil]
    # @raise [ArgumentError] If the glossary ID, +source_lang+ or +target_lang+ is empty, or the
    #   glossary has no ID, before any request.
    def delete_multilingual_glossary_dictionary(glossary, source_lang, target_lang)
      Requests::MultilingualGlossary::DestroyDictionary.new(api, glossary, source_lang,
                                                            target_lang).request
    end

    ##
    # Deletes a multilingual glossary.
    #
    # @param [String, DeepL::Resources::MultilingualGlossary] glossary ID or glossary.
    # @return [nil]
    # @raise [ArgumentError] If the glossary ID is empty or the glossary has no ID, before any
    #   request.
    def delete_multilingual_glossary(glossary)
      Requests::MultilingualGlossary::Destroy.new(api, glossary).request
    end

    ##
    # Creates a spoken terms collection, which improves the transcription of the given terms.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second collection.
    #
    # @param [String] name Name of the collection.
    # @param [Array<DeepL::Resources::SpokenTermsEntries, Hash>] term_lists One entry per
    #   language. A hash needs the keys +:lang+ and +:entries+ (an array of terms).
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::SpokenTerms] The created collection.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping surrounding whitespace or contains a control character.
    # @raise [ArgumentError] If the +lang+ of a term list is nil or empty, before any request.
    def create_spoken_terms(name, term_lists, **options)
      Requests::SpokenTerms::Create.new(api, name, term_lists, options).request
    end

    ##
    # Lists all spoken terms collections.
    #
    # @return [Array<DeepL::Resources::SpokenTerms>]
    def list_spoken_terms
      Requests::SpokenTerms::List.new(api).request
    end

    ##
    # Retrieves a spoken terms collection.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @return [DeepL::Resources::SpokenTerms]
    # @raise [DeepL::Exceptions::NotFound] If the collection does not exist.
    # @raise [ArgumentError] If the ID is empty or the collection has no ID, before any request.
    def get_spoken_terms(spoken_terms)
      Requests::SpokenTerms::Find.new(api, spoken_terms).request
    end

    ##
    # Renames a collection and/or merges terms into its lists. Arguments left +nil+ are not
    # sent; without any, an empty object is sent.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @param [String, nil] name New name.
    # @param [Array<DeepL::Resources::SpokenTermsEntries, Hash>, nil] term_lists Terms to merge
    #   into the list of each language; a new language adds a list.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::SpokenTerms] The updated collection.
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping or contains a control character.
    # @raise [ArgumentError] If the ID is empty, the collection has no ID, or the +lang+ of a term
    #   list is nil or empty, before any request.
    def update_spoken_terms(spoken_terms, name: nil, term_lists: nil, **options)
      Requests::SpokenTerms::Update.new(api, spoken_terms, name, term_lists, options).request
    end

    ##
    # Deletes a spoken terms collection.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @return [nil]
    # @raise [ArgumentError] If the ID is empty or the collection has no ID, before any request.
    def delete_spoken_terms(spoken_terms)
      Requests::SpokenTerms::Destroy.new(api, spoken_terms).request
    end

    ##
    # Retrieves the terms of one language of a collection.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @param [String] lang Language code, for example +'en'+.
    # @return [DeepL::Resources::SpokenTermsEntries]
    # @raise [ArgumentError] If the ID is empty, the collection has no ID, or +lang+ is nil or
    #   empty, before any request.
    def get_spoken_terms_entries(spoken_terms, lang)
      Requests::SpokenTerms::Entries.new(api, spoken_terms, lang).request
    end

    ##
    # Replaces the terms of one language, or adds the list if the language is new.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @param [DeepL::Resources::SpokenTermsEntries, Hash] entries The language and its terms; a
    #   hash needs the keys +:lang+ and +:entries+.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::SpokenTermsList]
    # @raise [DeepL::Exceptions::ValidationError] (an ArgumentError) If a term is empty after
    #   stripping or contains a control character.
    # @raise [ArgumentError] If the ID is empty, the collection has no ID, or the +lang+ of the
    #   term list is nil or empty, before any request.
    def replace_spoken_terms_list(spoken_terms, entries, **options)
      Requests::SpokenTerms::ReplaceTermList.new(api, spoken_terms, entries, options).request
    end

    ##
    # Deletes the term list of one language of a collection.
    #
    # @param [String, DeepL::Resources::SpokenTerms] spoken_terms ID or collection.
    # @param [String] lang Language code, for example +'en'+.
    # @return [nil]
    # @raise [ArgumentError] If the ID is empty, the collection has no ID, or +lang+ is nil or
    #   empty, before any request.
    def delete_spoken_terms_list(spoken_terms, lang)
      Requests::SpokenTerms::DestroyTermList.new(api, spoken_terms, lang).request
    end

    ##
    # Lists style rule lists, one page at a time. Arguments left +nil+ are not sent.
    #
    # @param [Integer, nil] page Index of the page, starting at 0 (API default: 0).
    # @param [Integer, nil] page_size Style rule lists per page (API default: 10).
    # @param [Boolean, nil] detailed Whether to include +configured_rules+ and
    #   +custom_instructions+.
    # @return [Array<DeepL::Resources::StyleRule>]
    def get_all_style_rules(page: nil, page_size: nil, detailed: nil)
      options = { page: page, page_size: page_size, detailed: detailed }.compact
      Requests::StyleRule::List.new(api, options).request
    end

    ##
    # Creates a style rule list. Keywords left +nil+ are not sent.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second style rule list.
    #
    # @param [String] name Name of the style rule list.
    # @param [String] language Language the rules apply to, for example +'en'+.
    # @param [Hash, nil] configured_rules Category -> rule -> value, sent as given.
    # @param [Array<Hash>, nil] custom_instructions Instructions in the wire shape
    #   (+label+, +prompt+ and optionally +source_language+), sent as given.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::StyleRule] The created style rule list.
    # @raise [ArgumentError] If +name+ or +language+ is empty, or a custom instruction's
    #   +source_language+ is empty, before any request.
    def create_style_rule(name, language, configured_rules: nil, custom_instructions: nil,
                          **options)
      options = options.merge(configured_rules: configured_rules,
                              custom_instructions: custom_instructions).compact
      Requests::StyleRule::Create.new(api, name, language, options).request
    end

    ##
    # Retrieves a style rule list, including its configured rules and custom instructions.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @return [DeepL::Resources::StyleRule]
    # @raise [DeepL::Exceptions::NotFound] If the style rule list does not exist.
    # @raise [ArgumentError] If the style rule ID is empty or the list has no ID, before any
    #   request.
    def get_style_rule(style_rule)
      Requests::StyleRule::Find.new(api, style_rule).request
    end

    ##
    # Renames a style rule list.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [String] name New name.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::StyleRule] The updated style rule list.
    # @raise [ArgumentError] If the style rule ID or +name+ is empty, or the list has no ID, before
    #   any request.
    def update_style_rule_name(style_rule, name, **options)
      Requests::StyleRule::Update.new(api, style_rule, name, options).request
    end

    ##
    # Replaces the configured rules of a style rule list.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [Hash] configured_rules Category -> rule -> value, sent as the request body.
    # @param [Hash] options +:extra_body_parameters+, added to the body as further keys.
    # @return [DeepL::Resources::StyleRule] The updated style rule list.
    # @raise [ArgumentError] If the style rule ID is empty or the list has no ID, before any
    #   request.
    def update_style_rule_configured_rules(style_rule, configured_rules, **options)
      Requests::StyleRule::UpdateConfiguredRules.new(api, style_rule, configured_rules,
                                                     options).request
    end

    ##
    # Deletes a style rule list.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @return [nil]
    # @raise [ArgumentError] If the style rule ID is empty or the list has no ID, before any
    #   request.
    def delete_style_rule(style_rule)
      Requests::StyleRule::Destroy.new(api, style_rule).request
      nil
    end

    ##
    # Adds a custom instruction to a style rule list. +source_language+ is not sent if +nil+.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second custom instruction.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [String] label Label of the instruction.
    # @param [String] prompt The instruction.
    # @param [String, nil] source_language Source language the instruction applies to.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::CustomInstruction] The created instruction.
    # @raise [ArgumentError] If the style rule ID, +label+ or +prompt+ is empty, +source_language+
    #   is empty (+nil+ leaves it unset), or the list has no ID, before any request.
    def create_style_rule_custom_instruction(style_rule, label, prompt, source_language: nil,
                                             **options)
      Requests::StyleRule::CreateCustomInstruction.new(api, style_rule, label, prompt,
                                                       source_language, options).request
    end

    ##
    # Retrieves a custom instruction of a style rule list.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [String, DeepL::Resources::CustomInstruction] instruction_id ID or instruction.
    # @return [DeepL::Resources::CustomInstruction]
    # @raise [DeepL::Exceptions::NotFound] If the instruction does not exist.
    # @raise [ArgumentError] If the style rule or instruction ID is empty or the object has no ID,
    #   before any request.
    def get_style_rule_custom_instruction(style_rule, instruction_id)
      Requests::StyleRule::FindCustomInstruction.new(api, style_rule, instruction_id).request
    end

    ##
    # Replaces a custom instruction of a style rule list. +source_language+ is not sent if
    # +nil+.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [String, DeepL::Resources::CustomInstruction] instruction_id ID or instruction.
    # @param [String] label Label of the instruction.
    # @param [String] prompt The instruction.
    # @param [String, nil] source_language Source language the instruction applies to.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::CustomInstruction] The updated instruction.
    # @raise [ArgumentError] If an ID, +label+ or +prompt+ is empty, +source_language+ is empty
    #   (+nil+ leaves it unset), or an object has no ID, before any request.
    def update_style_rule_custom_instruction(style_rule, instruction_id, label, prompt,
                                             source_language: nil, **options)
      Requests::StyleRule::UpdateCustomInstruction.new(api, style_rule, instruction_id, label,
                                                       prompt, source_language,
                                                       options).request
    end

    ##
    # Deletes a custom instruction of a style rule list.
    #
    # @param [String, DeepL::Resources::StyleRule] style_rule ID or style rule list.
    # @param [String, DeepL::Resources::CustomInstruction] instruction_id ID or instruction.
    # @return [nil]
    # @raise [ArgumentError] If the style rule or instruction ID is empty or the object has no ID,
    #   before any request.
    def delete_style_rule_custom_instruction(style_rule, instruction_id)
      Requests::StyleRule::DestroyCustomInstruction.new(api, style_rule, instruction_id).request
      nil
    end

    ##
    # Lists style profiles, one page at a time. Arguments left +nil+ are not sent.
    #
    # @param [Integer, nil] page Index of the page, starting at 0 (API default: 0).
    # @param [Integer, nil] page_size Style profiles per page (API default: 10, at most 100).
    # @return [Array<DeepL::Resources::StyleProfile>]
    def list_style_profiles(page: nil, page_size: nil)
      Requests::StyleProfile::List.new(api, { page: page, page_size: page_size }.compact).request
    end

    ##
    # Creates a style profile, which links glossaries, style rule lists and translation
    # memories. Keywords left +nil+ are not sent. If a component cannot be used, the request
    # fails and no style profile is created.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second style profile.
    #
    # @param [String] name Name of the style profile.
    # @param [String, nil] description Free-text description.
    # @param [String, nil] industry The industry the style profile is written for.
    # @param [Array<String, DeepL::Resources::Glossary, DeepL::Resources::MultilingualGlossary>,
    #   nil] glossary_ids Glossaries to link (IDs or objects), highest priority first.
    # @param [Array<String, DeepL::Resources::StyleRule>, nil] style_rule_ids Style rule lists.
    # @param [Array<String, DeepL::Resources::TranslationMemory>, nil] translation_memory_ids
    #   Translation memories.
    # @param [Boolean, nil] glossary_priority_order_enabled Whether the order of +glossary_ids+
    #   sets priority.
    # @param [Hash] options +:extra_body_parameters+, a hash added to the request body last.
    # @return [DeepL::Resources::StyleProfile] The created style profile.
    def create_style_profile(name, description: nil, industry: nil, glossary_ids: nil, # rubocop:disable Metrics/ParameterLists
                             style_rule_ids: nil, translation_memory_ids: nil,
                             glossary_priority_order_enabled: nil, **options)
      fields = { description: description, industry: industry, glossary_ids: glossary_ids,
                 style_rule_ids: style_rule_ids, translation_memory_ids: translation_memory_ids,
                 glossary_priority_order_enabled: glossary_priority_order_enabled }
      Requests::StyleProfile::Create.new(api, name, fields, options).request
    end

    ##
    # Retrieves a style profile.
    #
    # @param [String, DeepL::Resources::StyleProfile] style_profile ID or style profile.
    # @return [DeepL::Resources::StyleProfile]
    # @raise [ArgumentError] If the ID is empty.
    # @raise [DeepL::Exceptions::NotFound] If the style profile does not exist.
    def get_style_profile(style_profile)
      Requests::StyleProfile::Find.new(api, style_profile).request
    end

    ##
    # Updates a style profile. Keywords left +nil+ are not sent and leave the field unchanged;
    # without any, an empty object is sent. An empty string clears +description+ or +industry+.
    # A component list replaces the linked list in full; an empty array unlinks all components
    # of that kind.
    #
    # @param [String, DeepL::Resources::StyleProfile] style_profile ID or style profile.
    # @param [String, nil] name New name.
    # @param [Hash] options The keywords of #create_style_profile, including
    #   +:extra_body_parameters+.
    # @return [DeepL::Resources::StyleProfile] The updated style profile.
    # @raise [ArgumentError] If the ID is empty.
    def update_style_profile(style_profile, name: nil, description: nil, industry: nil, # rubocop:disable Metrics/ParameterLists
                             glossary_ids: nil, style_rule_ids: nil, translation_memory_ids: nil,
                             glossary_priority_order_enabled: nil, **options)
      fields = { name: name, description: description, industry: industry,
                 glossary_ids: glossary_ids, style_rule_ids: style_rule_ids,
                 translation_memory_ids: translation_memory_ids,
                 glossary_priority_order_enabled: glossary_priority_order_enabled }
      Requests::StyleProfile::Update.new(api, style_profile, fields, options).request
    end

    ##
    # Deletes a style profile.
    #
    # @param [String, DeepL::Resources::StyleProfile] style_profile ID or style profile.
    # @return [nil]
    # @raise [ArgumentError] If the ID is empty.
    def delete_style_profile(style_profile)
      Requests::StyleProfile::Destroy.new(api, style_profile).request
      nil
    end

    ##
    # Lists translation memories, one page at a time. Arguments left +nil+ are not sent.
    #
    # @param [Integer, nil] page Index of the page, starting at 0 (API default: 0).
    # @param [Integer, nil] page_size Translation memories per page (API default: 10).
    # @return [Array<DeepL::Resources::TranslationMemory>]
    def list_translation_memories(page: nil, page_size: nil)
      translation_memories.list({ page: page, page_size: page_size }.compact)
    end

    ##
    # Retrieves a translation memory.
    #
    # @param [String, DeepL::Resources::TranslationMemory] translation_memory ID or translation
    #   memory.
    # @return [DeepL::Resources::TranslationMemory]
    # @raise [DeepL::Exceptions::NotFound] If the translation memory does not exist.
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def get_translation_memory(translation_memory)
      translation_memories.find(translation_memory)
    end

    ##
    # Deletes a translation memory.
    #
    # @param [String, DeepL::Resources::TranslationMemory] translation_memory ID or translation
    #   memory.
    # @return [nil]
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def delete_translation_memory(translation_memory)
      translation_memories.destroy(translation_memory)
      nil
    end

    ##
    # Retrieves one page of the segments of a translation memory. Pagination is cursor-based:
    # omit +page_cursor+ on the first call, then pass the +next_page_cursor+ of the previous page
    # until it is +nil+. Arguments left +nil+ are not sent.
    #
    # @param [String, DeepL::Resources::TranslationMemory] translation_memory ID or translation
    #   memory.
    # @param [Integer, nil] page_size Segments per page, 1-100 (API default: 50).
    # @param [String, nil] page_cursor +next_page_cursor+ of the previous page.
    # @param [String, nil] filter_text Substring matched against source and target texts, at
    #   least 2 characters.
    # @param [Boolean, nil] filter_case_sensitive Whether +filter_text+ is case-sensitive (API
    #   default: false).
    # @return [DeepL::Resources::TranslationMemorySegments]
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def list_translation_memory_segments(translation_memory, page_size: nil, page_cursor: nil,
                                         filter_text: nil, filter_case_sensitive: nil)
      options = { page_size: page_size, page_cursor: page_cursor, filter_text: filter_text,
                  filter_case_sensitive: filter_case_sensitive }.compact
      translation_memories.segments(translation_memory, options)
    end

    ##
    # Creates an import job for a new translation memory. Upload the TMX file to the returned
    # upload URL with #upload_translation_memory_file, then wait for the job with
    # #wait_until_translation_memory_job_done. Keywords left +nil+ are not sent.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second import job.
    #
    # @param [String] file_name Name of the TMX file, for example +'legal.tmx'+.
    # @param [Integer] content_length Size of the file in bytes.
    # @param [String, nil] content_type MIME type of the file (API default: +application/xml+).
    # @param [String, nil] display_name Name of the translation memory (API default: the file
    #   name).
    # @param [Hash, nil] extra_body_parameters A hash added to the request body last.
    # @return [DeepL::Resources::TranslationMemoryImport] The job ID and the upload URL.
    # @raise [ArgumentError] If +file_name+ is empty or +content_length+ is not positive, before
    #   any request.
    def create_translation_memory_import(file_name, content_length, content_type: nil,
                                         display_name: nil, extra_body_parameters: nil)
      translation_memories.create_import(file_name, content_length,
                                         content_type: content_type, display_name: display_name,
                                         extra_body_parameters: extra_body_parameters)
    end

    ##
    # Uploads a TMX file to the upload URL of an import job, which starts the processing. The
    # upload URL is a pre-signed storage URL: no +Authorization+ header and no configured
    # +headers+ are sent to it.
    #
    # @param [DeepL::Resources::TranslationMemoryImport, String] translation_memory_import The
    #   import, or its upload URL.
    # @param [String] content Content of the TMX file.
    # @param [String, nil] content_type MIME type of the file, must match the one of the import
    #   job. +nil+ sends +application/xml+.
    # @return [nil]
    # @raise [DeepL::Exceptions::Error] If the storage URL replies with a non-2xx status; the error
    #   carries +http_status_code+, and +should_retry?+ is true for 429 and 5xx.
    # @raise [ArgumentError] If the upload URL is empty, before any request.
    def upload_translation_memory_file(translation_memory_import, content, content_type: nil)
      translation_memories.upload_file(translation_memory_import, content,
                                       content_type: content_type)
    end

    ##
    # Imports a TMX file as a new translation memory: creates the import job, uploads the file
    # and waits until the job is completed.
    #
    # Creating the import job is retried only after failures that show the request was not processed
    # (HTTP 429 and transient network failures while connecting, such as DNS resolution errors,
    # refused connections, unreachable hosts or networks, connection timeouts and resets during the
    # TLS or proxy handshake), so that a retry cannot create a second import job.
    #
    # @param [String] input_path Path of the TMX file.
    # @param [String, nil] display_name Name of the translation memory (API default: the file
    #   name).
    # @param [String, nil] content_type MIME type of the file, declared in the import job and
    #   sent with the upload. +nil+ uses +application/xml+.
    # @param [Numeric, nil] timeout_s Maximum time in seconds to wait for the job, +nil+ to wait
    #   until it is completed. The API reports +awaiting_input+ for a while after the upload.
    # @param [Hash, nil] extra_body_parameters A hash added to the body of the import job request
    #   last.
    # @return [DeepL::Resources::TranslationMemoryJob] The completed job; its result carries the
    #   ID of the new translation memory.
    # @raise [ArgumentError] If the file does not exist, before any request is sent.
    # @raise [DeepL::Exceptions::TranslationMemoryJobError] For any other failure, the original
    #   error as +cause+: an empty or unreadable file (before any request), an invalid argument or
    #   failure of the job creation, a failed upload, a job that fails or expires (with the API's
    #   error message), or an expired +timeout_s+. +job_id+ is set once the job was created, +job+
    #   is the last status fetched (+nil+ before the first status check); +http_status_code+ and
    #   +should_retry?+ are those of a DeepL error cause.
    def import_translation_memory_from_filepath(input_path, display_name: nil, content_type: nil,
                                                timeout_s: nil, extra_body_parameters: nil)
      translation_memories.import_from_filepath(
        input_path, display_name: display_name, content_type: content_type, timeout_s: timeout_s,
                    extra_body_parameters: extra_body_parameters
      )
    end

    ##
    # Creates an export job for a translation memory. Wait for it with
    # #wait_until_translation_memory_job_done, then download the TMX file with
    # #download_translation_memory_export.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second export job.
    #
    # @param [String, DeepL::Resources::TranslationMemory] translation_memory ID or translation
    #   memory.
    # @return [DeepL::Resources::TranslationMemoryExport] The job ID, and whether the API reused
    #   a previously completed export.
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def create_translation_memory_export(translation_memory)
      translation_memories.create_export(translation_memory)
    end

    ##
    # Downloads the TMX file of a completed export job to +output_path+. The download URL is a
    # pre-signed storage URL: no +Authorization+ header and no configured +headers+ are sent to
    # it.
    #
    # @param [DeepL::Resources::TranslationMemoryJob] job The completed export job, as returned
    #   by #wait_until_translation_memory_job_done.
    # @param [String] output_path Path to write the file to. Must not exist.
    # @return [nil]
    # @raise [DeepL::Exceptions::Error] If the job has no download URL, for example because it is
    #   not completed yet, before any request.
    # @raise [SystemCallError] +Errno::EEXIST+ if +output_path+ exists, +Errno::ENOENT+ or
    #   +Errno::EACCES+ if its directory is missing or not writable (checked before the request),
    #   or the error of writing the file.
    # @raise [DeepL::Exceptions::Error] If the download fails.
    def download_translation_memory_export(job, output_path)
      translation_memories.download_export(job, output_path)
      nil
    end

    ##
    # Exports a translation memory to a TMX file: creates the export job, waits until it is
    # completed and writes the file to +output_path+.
    #
    # Starting the export is retried only after failures that show the request was not processed
    # (HTTP 429 and transient network failures while connecting, such as DNS resolution errors,
    # refused connections, unreachable hosts or networks, connection timeouts and resets during the
    # TLS or proxy handshake), so that a retry cannot create a second export job.
    #
    # @param [String, DeepL::Resources::TranslationMemory] translation_memory ID or translation
    #   memory.
    # @param [String] output_path Path to write the file to. Must not exist.
    # @param [Numeric, nil] timeout_s Maximum time in seconds to wait for the job, +nil+ to wait
    #   until it is completed.
    # @return [DeepL::Resources::TranslationMemoryJob] The completed job.
    # @raise [DeepL::Exceptions::TranslationMemoryJobError] For every failure, the original error
    #   as +cause+: +output_path+ exists or its directory does not exist or is not writable
    #   (checked before the job is created), an empty ID or an object without one, a failed job
    #   creation, a job that fails or expires (with the API's error message), an expired
    #   +timeout_s+, a failed download or a failure writing the file. +job_id+ is set once the job
    #   was created, +job+ is the last status fetched (+nil+ before the first status check);
    #   +http_status_code+ and +should_retry?+ are those of a DeepL error cause.
    def export_translation_memory_to_filepath(translation_memory, output_path, timeout_s: nil)
      translation_memories.export_to_filepath(translation_memory, output_path,
                                              timeout_s: timeout_s)
    end

    ##
    # Retrieves the status of a translation memory import or export job once.
    #
    # @param [String, DeepL::Resources::TranslationMemoryJob] job ID or job.
    # @return [DeepL::Resources::TranslationMemoryJob]
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def get_translation_memory_job(job)
      translation_memories.find_job(job)
    end

    ##
    # Polls a translation memory import or export job every 5 seconds until it is completed.
    #
    # @param [String, DeepL::Resources::TranslationMemoryJob] job ID or job.
    # @param [Numeric, nil] timeout_s Maximum time to wait in seconds, +nil+ to wait until the
    #   job is completed, failed or expired. The last wait is cut so that the call never waits
    #   past +timeout_s+. A job whose file is never uploaded does not finish.
    # @return [DeepL::Resources::TranslationMemoryJob] The completed job.
    # @raise [DeepL::Exceptions::Error] If the job fails or expires (with the API's error
    #   message), or +timeout_s+ expires.
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def wait_until_translation_memory_job_done(job, timeout_s: nil)
      translation_memories.wait_until_job_done(job, timeout_s: timeout_s)
    end

    ##
    # Lists example documents, newest first, one page at a time. Only fully imported documents
    # are listed. Arguments left +nil+ are not sent.
    #
    # @param [Integer, nil] page Index of the page, starting at 0 (API default: 0).
    # @param [Integer, nil] page_size Example documents per page (API default: 10).
    # @return [Array<DeepL::Resources::ExampleDocument>]
    def list_example_documents(page: nil, page_size: nil)
      example_documents.list({ page: page, page_size: page_size }.compact)
    end

    ##
    # Retrieves an example document. Its content cannot be retrieved.
    #
    # @param [String, DeepL::Resources::ExampleDocument] example_document ID or example document.
    # @return [DeepL::Resources::ExampleDocument]
    # @raise [DeepL::Exceptions::NotFound] If the example document does not exist.
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def get_example_document(example_document)
      example_documents.find(example_document)
    end

    ##
    # Deletes an example document. Deleting an already deleted example document succeeds.
    #
    # @param [String, DeepL::Resources::ExampleDocument] example_document ID or example document.
    # @return [nil]
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def delete_example_document(example_document)
      example_documents.destroy(example_document)
      nil
    end

    ##
    # Creates an import job for a new example document. Upload the file to the returned upload
    # URL with #upload_example_document_file, then wait for the job with
    # #wait_until_example_document_job_done. Keywords left +nil+ are not sent.
    #
    # Creation is retried only after failures that show the request was not processed (HTTP 429 and
    # transient network failures while connecting, such as DNS resolution errors, refused
    # connections, unreachable hosts or networks, connection timeouts and resets during the TLS or
    # proxy handshake), so that a retry cannot create a second import job.
    #
    # @param [String] file_name Name of the file, for example +'newsletter.txt'+. Its extension
    #   decides how the file is read.
    # @param [Integer] content_length Size of the file in bytes.
    # @param [String, nil] content_type MIME type of the file.
    # @param [String, nil] display_name Name of the example document (API default: the file
    #   name).
    # @param [Hash, nil] extra_body_parameters A hash added to the request body last.
    # @return [DeepL::Resources::ExampleDocumentImport] The job ID and the upload URL.
    # @raise [ArgumentError] If +file_name+ is empty or +content_length+ is not positive, before
    #   any request.
    def create_example_document_import(file_name, content_length, content_type: nil,
                                       display_name: nil, extra_body_parameters: nil)
      example_documents.create_import(file_name, content_length,
                                      content_type: content_type, display_name: display_name,
                                      extra_body_parameters: extra_body_parameters)
    end

    ##
    # Uploads a file to the upload URL of an example document import job, which starts the
    # processing. The upload URL is a pre-signed storage URL: no +Authorization+ header and no
    # configured +headers+ are sent to it.
    #
    # @param [DeepL::Resources::ExampleDocumentImport, String] example_document_import The
    #   import, or its upload URL.
    # @param [String] content Content of the file.
    # @param [String, nil] content_type MIME type of the file, must match the one of the import
    #   job if that declared one. +nil+ sends +application/octet-stream+.
    # @return [nil]
    # @raise [DeepL::Exceptions::Error] If the storage URL replies with a non-2xx status; the error
    #   carries +http_status_code+, and +should_retry?+ is true for 429 and 5xx.
    # @raise [ArgumentError] If the upload URL is empty, before any request.
    def upload_example_document_file(example_document_import, content, content_type: nil)
      example_documents.upload_file(example_document_import, content, content_type: content_type)
    end

    ##
    # Imports a file as a new example document: creates the import job, uploads the file and
    # waits until the job is completed. The file name sent is the base name of +input_path+; its
    # extension decides how the file is read.
    #
    # Creating the import job is retried only after failures that show the request was not processed
    # (HTTP 429 and transient network failures while connecting, such as DNS resolution errors,
    # refused connections, unreachable hosts or networks, connection timeouts and resets during the
    # TLS or proxy handshake), so that a retry cannot create a second import job.
    #
    # @param [String] input_path Path of the file.
    # @param [String, nil] display_name Name of the example document (API default: the file
    #   name).
    # @param [String, nil] content_type MIME type of the file, declared in the import job and
    #   sent with the upload. +nil+ declares none and uploads as +application/octet-stream+.
    # @param [Numeric, nil] timeout_s Maximum time in seconds to wait for the job, +nil+ to wait
    #   until it is completed. The API reports +awaiting_input+ for a while after the upload.
    # @param [Hash, nil] extra_body_parameters A hash added to the body of the import job request
    #   last.
    # @return [DeepL::Resources::ExampleDocumentJob] The completed job; its
    #   +example_document_id+ is the ID of the new example document.
    # @raise [ArgumentError] If the file does not exist, before any request is sent.
    # @raise [DeepL::Exceptions::ExampleDocumentJobError] For any other failure, the original
    #   error as +cause+: an empty or unreadable file (before any request), an invalid argument or
    #   failure of the job creation, a failed upload, a job that fails or expires (with the API's
    #   error message), or an expired +timeout_s+. +job_id+ is set once the job was created, +job+
    #   is the last status fetched (+nil+ before the first status check); +http_status_code+ and
    #   +should_retry?+ are those of a DeepL error cause.
    def import_example_document_from_filepath(input_path, display_name: nil, content_type: nil,
                                              timeout_s: nil, extra_body_parameters: nil)
      example_documents.import_from_filepath(
        input_path, display_name: display_name, content_type: content_type, timeout_s: timeout_s,
                    extra_body_parameters: extra_body_parameters
      )
    end

    ##
    # Retrieves the status of an example document import job once.
    #
    # @param [String, DeepL::Resources::ExampleDocumentJob] job ID or job.
    # @return [DeepL::Resources::ExampleDocumentJob]
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def get_example_document_job(job)
      example_documents.find_job(job)
    end

    ##
    # Polls an example document import job every 5 seconds until it is completed.
    #
    # @param [String, DeepL::Resources::ExampleDocumentJob] job ID or job.
    # @param [Numeric, nil] timeout_s Maximum time to wait in seconds, +nil+ to wait until the
    #   job is completed, failed or expired. The last wait is cut so that the call never waits
    #   past +timeout_s+. A job whose file is never uploaded does not finish.
    # @return [DeepL::Resources::ExampleDocumentJob] The completed job.
    # @raise [DeepL::Exceptions::Error] If the job fails or expires (with the API's error
    #   message), or +timeout_s+ expires.
    # @raise [ArgumentError] If the ID is empty or the object has no ID, before any request.
    def wait_until_example_document_job_done(job, timeout_s: nil)
      example_documents.wait_until_job_done(job, timeout_s: timeout_s)
    end

    def inspect
      "#<#{self.class.name} server_url=#{configuration.host}>"
    end

    private

    attr_reader :api

    def translation_memories
      @translation_memories ||= Utils::TranslationMemoryOperations.new(api)
    end

    def example_documents
      @example_documents ||= Utils::ExampleDocumentOperations.new(api)
    end

    def configuration
      api.configuration
    end

    def check_document_output_path(output_path)
      Utils::OutputPath.check!(output_path)
    rescue Errno::EEXIST
      raise Exceptions::DocumentTranslationError.new('File already exists at output path', nil)
    rescue SystemCallError => e
      raise Exceptions::DocumentTranslationError.new("Cannot write to output path: #{e.message}",
                                                     nil, e)
    end

    def csv_dictionary(source_lang, target_lang, csv)
      csv = csv.read if csv.respond_to?(:read)
      { source_lang: source_lang, target_lang: target_lang, entries: csv, entries_format: 'csv' }
    end

    # Like #csv_dictionary, but raises ArgumentError for empty or whitespace-only CSV content.
    def non_empty_csv_dictionary(source_lang, target_lang, csv)
      dictionary = csv_dictionary(source_lang, target_lang, csv)
      check_csv_entries!([dictionary])
      dictionary
    end

    # Raises ArgumentError if a dictionary hash gives its entries as a CSV string that is empty or
    # whitespace only. Other dictionaries are checked when the request body is built.
    def check_csv_entries!(dictionaries)
      return unless (dictionaries || []).any? { |dictionary| empty_csv_entries?(dictionary) }

      raise ArgumentError, 'CSV content must not be empty'
    end

    # Reads +:entries+ and +:entries_format+ like the request body does (symbol or string key).
    def empty_csv_entries?(dictionary)
      return false unless dictionary.is_a?(Hash)

      value = ->(key) { dictionary[key] || dictionary[key.to_s] }
      entries = value.call(:entries)
      value.call(:entries_format) == 'csv' && entries.is_a?(String) && entries.strip.empty?
    end
  end
end

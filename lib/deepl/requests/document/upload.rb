# Copyright 2024 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

module DeepL
  module Requests
    module Document
      class Upload < Base # rubocop:disable Metrics/ClassLength
        attr_reader :input_file_path, :source_lang, :target_lang, :filename

        SUPPORTED_OPTIONS = %w[formality output_format enable_watermark].freeze
        accepts_options(*SUPPORTED_OPTIONS, :glossary, :glossary_ids, :style_rule, :style_profile,
                        :translation_memory, :translation_memory_ids,
                        :translation_memory_threshold, :custom_instructions)

        def initialize(api, input_file_path, source_lang, target_lang, filename = nil, # rubocop:disable Metrics/ParameterLists
                       options = {}, additional_headers = {})
          super(api, options, additional_headers)
          @input_file_path = input_file_path
          @source_lang = source_lang
          @target_lang = target_lang
          @filename = filename
          validate_languages!(source_lang, target_lang)
          validate_document_translation_memory_threshold!
          validate_glossary_source_lang!
        end

        def request
          File.open(input_file_path, 'rb') do |input_file|
            form_data = build_base_form_data(input_file)
            apply_extra_body_parameters_to_form(form_data)
            build_doc_handle(*execute_request_with_retries(post_request_with_file(form_data),
                                                           [input_file]))
          end
        end

        def details
          "HTTP Headers: #{loggable_headers}\nPayload #{[
            ['file', "File at #{input_file_path} opened in binary mode"],
            ['source_lang', source_lang], ['target_lang', target_lang], ['filename', filename]
          ]}"
        end

        def to_s
          "POST #{uri.request_uri}"
        end

        private

        # Text translation detects the source language for glossaries; documents do not.
        def validate_glossary_source_lang!
          return unless option?(:glossary) && source_lang.nil?

          raise ArgumentError, 'The `glossary` option requires `source_lang` to be set'
        end

        # Documents also accept the threshold with a non-empty `translation_memory_ids` list.
        def validate_document_translation_memory_threshold!
          validate_translation_memory_threshold!(
            memory_given: option?(:translation_memory) || !translation_memory_ids.empty?,
            memory_options: '`translation_memory` or `translation_memory_ids`'
          )
        end

        # A repeated creation request could create a second resource.
        def retry_only_unprocessed?
          true
        end

        def build_base_form_data(input_file)
          form_data = [['file', input_file]]
          form_data.push(['source_lang', source_lang]) unless source_lang.nil?
          form_data.push(['target_lang', target_lang])
          filename_param = filename || File.basename(input_file_path)
          form_data.push(['filename', filename_param]) unless filename_param.nil?
          add_extra_options_to_form(form_data)
          form_data
        end

        def add_extra_options_to_form(form_data)
          add_supported_options_to_form(form_data)
          add_glossary_ids_to_form(form_data)
          add_glossary_to_form(form_data)
          add_style_rule_to_form(form_data)
          add_style_profile_to_form(form_data)
          add_translation_memory_to_form(form_data)
          add_translation_memory_ids_to_form(form_data)
          add_translation_memory_threshold_to_form(form_data)
          add_custom_instructions_to_form(form_data)
        end

        # Validates and serializes the `glossary_ids` option (see
        # `DeepL::Requests::Base#build_glossary_ids_param`) and appends it to the form data as a
        # comma-separated `glossary_ids` field. Requires `source_lang`, cannot be combined with
        # the singular `glossary` option, and allows at most 5 IDs.
        def add_glossary_ids_to_form(form_data)
          glossary_ids = build_glossary_ids_param
          # Text translation detects the source language for glossaries; documents do not.
          if !glossary_ids.nil? && source_lang.nil?
            raise ArgumentError, 'The `glossary_ids` option requires `source_lang` to be set'
          end

          form_data.push(['glossary_ids', glossary_ids.join(',')]) unless glossary_ids.nil?
        end

        # Resolves the `glossary` option (an ID string, a `DeepL::Resources::Glossary` or a
        # `DeepL::Resources::MultilingualGlossary`) and appends it as a `glossary_id` field.
        def add_glossary_to_form(form_data)
          glossary_id = build_glossary_param
          form_data.push(['glossary_id', glossary_id]) unless glossary_id.nil?
        end

        # Serializes the `style_rule` option and appends it to the form data as a `style_id`
        # field. Mirrors text translation: accepts either a style rule ID string or a
        # `DeepL::Resources::StyleRule` object.
        def add_style_rule_to_form(form_data)
          style_id = take_resource_option(:style_rule, [DeepL::Resources::StyleRule], :style_id)
          form_data.push(['style_id', style_id]) unless style_id.nil?
        end

        # Serializes the `style_profile` option (a style profile ID string or a
        # `DeepL::Resources::StyleProfile` object) as a `style_profile_id` field.
        def add_style_profile_to_form(form_data)
          profile_id = take_resource_option(:style_profile, [DeepL::Resources::StyleProfile],
                                            :style_profile_id)
          form_data.push(['style_profile_id', profile_id]) unless profile_id.nil?
        end

        # Serializes the `translation_memory` option and appends it to the form data as a
        # `translation_memory_id` field. Mirrors text translation: the `translation_memory`
        # option accepts either a translation memory ID string or a
        # `DeepL::Resources::TranslationMemory` object.
        def add_translation_memory_to_form(form_data)
          tm_id = take_resource_option(:translation_memory, [DeepL::Resources::TranslationMemory],
                                       :translation_memory_id)
          form_data.push(['translation_memory_id', tm_id]) unless tm_id.nil?
        end

        # The IDs of the `translation_memory_ids` option (IDs or `DeepL::Resources::TranslationMemory`
        # objects); empty if the option is unset, nil or an empty list.
        def translation_memory_ids
          Array(option(:translation_memory_ids)).map do |memory|
            resource_id!('An entry of `translation_memory_ids`', memory,
                         [DeepL::Resources::TranslationMemory], :translation_memory_id)
          end
        end

        # Appends the `translation_memory_ids` option as one comma-separated field; an empty list
        # is not sent.
        def add_translation_memory_ids_to_form(form_data)
          ids = translation_memory_ids
          delete_option(:translation_memory_ids)
          form_data.push(['translation_memory_ids', ids.join(',')]) unless ids.empty?
        end

        # Appends the `custom_instructions` option as one field holding a JSON array of strings;
        # instructions may contain commas, so they are never comma-joined. Empty is not sent.
        def add_custom_instructions_to_form(form_data)
          instructions = Array(delete_option(:custom_instructions))
          return if instructions.empty?

          form_data.push(['custom_instructions', JSON.generate(instructions)])
        end

        # Serializes the `translation_memory_threshold` option (integer 0-100) and appends it to
        # the form data as a `translation_memory_threshold` field, mirroring text translation.
        def add_translation_memory_threshold_to_form(form_data)
          return unless option?(:translation_memory_threshold)

          threshold = delete_option(:translation_memory_threshold)
          return if threshold.nil?

          form_data.push(['translation_memory_threshold', threshold.to_s])
        end

        def add_supported_options_to_form(form_data)
          SUPPORTED_OPTIONS.each do |option_name|
            option_value = option(option_name)
            form_data.push([option_name, option_value.to_s]) unless option_value.nil?
          end
        end

        def build_doc_handle(request, response)
          parsed_response = JSON.parse(response.body)
          Resources::DocumentHandle.new(parsed_response['document_id'],
                                        parsed_response['document_key'], request, response,
                                        api: api)
        end

        def path
          'document'
        end
      end
    end
  end
end

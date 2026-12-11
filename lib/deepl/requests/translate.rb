# Copyright 2018 Daniel Herzog
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Requests
    class Translate < Base # rubocop:disable Metrics/ClassLength
      STRING_TO_BOOLEAN_MAP = { '1' => true, '0' => false }.freeze
      BOOLEAN_TO_STRING_MAP = { true => '1', false => '0' }.freeze
      STRING_TO_BOOLEAN_CONVERSION = ->(value) { STRING_TO_BOOLEAN_MAP[value] }
      BOOLEAN_TO_STRING_CONVERSION = ->(value) { BOOLEAN_TO_STRING_MAP[value] }
      STRING_TO_ARRAY_CONVERSION = lambda { |value|
        if value.nil?
          nil
        else
          (value.is_a?(Array) ? value : value.split(','))
        end
      }.freeze
      # A custom instruction may contain commas, so a single string is one instruction.
      STRING_TO_SINGLE_ELEMENT_ARRAY_CONVERSION = lambda { |value|
        value.is_a?(String) ? [value] : value
      }.freeze
      OPTIONS_CONVERSIONS = {
        split_sentences: BOOLEAN_TO_STRING_CONVERSION,
        preserve_formatting: STRING_TO_BOOLEAN_CONVERSION,
        outline_detection: STRING_TO_BOOLEAN_CONVERSION,
        show_translation_memory_matches: STRING_TO_BOOLEAN_CONVERSION,
        splitting_tags: STRING_TO_ARRAY_CONVERSION,
        non_splitting_tags: STRING_TO_ARRAY_CONVERSION,
        ignore_tags: STRING_TO_ARRAY_CONVERSION,
        custom_instructions: STRING_TO_SINGLE_ELEMENT_ARRAY_CONVERSION
      }.freeze
      # Options that cannot be combined with +customizations+, in the order the conflict check
      # names them.
      CUSTOMIZATIONS_CONFLICTS = %i[glossary glossary_ids style_rule style_profile
                                    translation_memory translation_memory_threshold
                                    custom_instructions].freeze
      DEPRECATED_OPTIONS = (CUSTOMIZATIONS_CONFLICTS - [:style_profile]).freeze

      accepts_options :glossary, :glossary_ids, :style_rule, :style_profile, :translation_memory,
                      :translation_memory_threshold, :show_translation_memory_matches,
                      :formality, :split_sentences, :preserve_formatting, :context,
                      :tag_handling, :tag_handling_version,
                      :outline_detection, :splitting_tags, :non_splitting_tags, :ignore_tags,
                      :model_type, :custom_instructions, :customizations

      attr_reader :text, :source_lang, :target_lang, :ignore_tags, :splitting_tags,
                  :non_splitting_tags, :model_type, :custom_instructions, :tag_handling_version

      def initialize(api, text, source_lang, target_lang, options = {}, additional_headers = {})
        super(api, options, additional_headers)
        @text = text
        @source_lang = source_lang
        @target_lang = target_lang
        validate_customizations!
        warn_deprecated_options
        validate_text!(text)
        validate_languages!(source_lang, target_lang)
        validate_translation_memory_threshold!

        tweak_parameters!
      end

      def request # rubocop:disable Metrics/AbcSize, Metrics/MethodLength, Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
        text_arrayified = text.is_a?(Array) ? text : [text]
        payload = { text: text_arrayified, target_lang: target_lang, show_billed_characters: true }
        payload[:source_lang] = source_lang unless source_lang.nil?

        style_id = take_resource_option(:style_rule, [DeepL::Resources::StyleRule], :style_id)
        payload[:style_id] = style_id unless style_id.nil?
        profile_id = take_resource_option(:style_profile, [DeepL::Resources::StyleProfile],
                                          :style_profile_id)
        payload[:style_profile_id] = profile_id unless profile_id.nil?
        tm_id = take_resource_option(:translation_memory, [DeepL::Resources::TranslationMemory],
                                     :translation_memory_id)
        payload[:translation_memory_id] = tm_id unless tm_id.nil?

        if option?(:translation_memory_threshold)
          threshold = delete_option(:translation_memory_threshold)
          payload[:translation_memory_threshold] = threshold unless threshold.nil?
        end

        glossary_ids = build_glossary_ids_param
        payload[:glossary_ids] = glossary_ids unless glossary_ids.nil?
        glossary_id = build_glossary_param
        payload[:glossary_id] = glossary_id unless glossary_id.nil?
        customizations = build_customizations_param
        payload[:customizations] = customizations unless customizations.nil?

        build_texts(*execute_request_with_retries(post_request(payload)))
      end

      def details
        "HTTP Headers: #{loggable_headers}\nPayload #{{ text: text, source_lang: source_lang,
                                                        target_lang: target_lang }}"
      end

      def to_s
        "POST #{uri.request_uri}"
      end

      private

      def tweak_parameters!
        OPTIONS_CONVERSIONS.each do |param, converter|
          next unless option?(param) && !converter[option(param)].nil?

          set_option(param, converter[option(param)])
        end
      end

      # @raise [DeepL::Exceptions::CustomizationsConflictError] If +customizations+ is combined
      #   with one of CUSTOMIZATIONS_CONFLICTS.
      # @raise [ArgumentError] If +customizations+ is not a DeepL::TranslationCustomizations.
      def validate_customizations!
        customizations = option(:customizations)
        return if customizations.nil?

        unless customizations.is_a?(TranslationCustomizations)
          raise ArgumentError, '`customizations` must be a DeepL::TranslationCustomizations'
        end

        conflict = CUSTOMIZATIONS_CONFLICTS.find { |name| !option(name).nil? }
        return if conflict.nil?

        raise Exceptions::CustomizationsConflictError,
              "Specify either #{conflict} or customizations, not both."
      end

      def warn_deprecated_options
        DEPRECATED_OPTIONS.each do |name|
          next if option(name).nil?

          Deprecation.warn_once_at_caller(
            "option #{name}",
            "[DEPRECATION] The #{name} option is deprecated, use customizations instead."
          )
        end
      end

      # Removes the +customizations+ option and returns its wire object with only the set fields.
      def build_customizations_param # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
        given = delete_option(:customizations)
        return nil if given.nil?

        {
          glossary_ids: given.glossary_ids && Array(given.glossary_ids).map do |glossary|
            glossary_id_string('An entry of `customizations.glossary_ids`', glossary)
          end,
          style_rule_id: given.style_rule && resource_id!('`customizations.style_rule`',
                                                          given.style_rule,
                                                          [DeepL::Resources::StyleRule], :style_id),
          custom_instructions: STRING_TO_SINGLE_ELEMENT_ARRAY_CONVERSION[given.custom_instructions],
          translation_memories: given.translation_memories&.map { translation_memory_entry(_1) },
          example_document_ids: example_document_ids_param(given.example_document_ids),
          on_no_match: given.on_no_match
        }.compact
      end

      def example_document_ids_param(documents)
        documents && Array(documents).map do |document|
          resource_id!('An entry of `customizations.example_document_ids`', document,
                       [DeepL::Resources::ExampleDocument], :example_document_id)
        end
      end

      def translation_memory_entry(memory)
        entry = { id: resource_id!('A `customizations.translation_memories` entry',
                                   memory.translation_memory,
                                   [DeepL::Resources::TranslationMemory], :translation_memory_id) }
        entry[:threshold] = memory.threshold unless memory.threshold.nil?
        entry
      end

      def build_texts(request, response)
        data = JSON.parse(response.body)

        texts = data['translations'].map { build_text(request, response, _1) }
        text.is_a?(Array) ? texts : texts.first
      end

      def build_text(request, response, translation)
        Resources::Text.new(
          translation['text'], translation['detected_source_language'],
          translation['model_type_used'], request, response,
          Utils::NumberParser.optional_count(translation['billed_characters']),
          optional_string(translation['tag_handling_version']), nil,
          build_result_customizations(translation['customizations'])
        )
      end

      def build_result_customizations(data)
        return nil if data.nil?

        skipped = data['skipped_translation_memories']&.map { build_skipped_translation_memory(_1) }
        matches = data['translation_memory_matches']&.map { build_translation_memory_match(_1) }
        Resources::TextResultCustomizations.new(
          glossary_ids: data['glossary_ids'], skipped_translation_memories: skipped,
          translation_memory_search_capped: data['translation_memory_search_capped'],
          translation_memory_matches: matches
        )
      end

      def build_skipped_translation_memory(entry)
        Resources::SkippedTranslationMemory.new(
          translation_memory_id: entry['translation_memory_id'], reason: entry['reason']
        )
      end

      def build_translation_memory_match(entry)
        Resources::TranslationMemoryMatch.new(
          translation_memory_id: entry['translation_memory_id'], segment_id: entry['segment_id'],
          match_score: optional_float(entry['match_score']),
          text_ranges: entry['text_ranges']&.map do |range|
            Resources::TextRange.new(start: Utils::NumberParser.optional_count(range['start']),
                                     end: Utils::NumberParser.optional_count(range['end']))
          end
        )
      end

      def optional_string(value)
        value if value.is_a?(String)
      end

      def optional_float(value)
        value.to_f if value.is_a?(Numeric)
      end

      def path
        'translate'
      end
    end
  end
end

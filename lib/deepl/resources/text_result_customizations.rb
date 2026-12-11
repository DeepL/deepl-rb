# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # The +customizations+ of a translated text. Every field is +nil+ when the response does not
    # contain it.
    class TextResultCustomizations
      # @return [Array<String>, nil] Glossaries applied to this text; empty when every glossary
      #   was skipped.
      attr_reader :glossary_ids
      # @return [Array<DeepL::Resources::SkippedTranslationMemory>, nil] Translation memories
      #   left out for this text.
      attr_reader :skipped_translation_memories
      # @return [Boolean, nil] Whether the translation memories were too large to search in full.
      attr_reader :translation_memory_search_capped
      # @return [Array<DeepL::Resources::TranslationMemoryMatch>, nil] Translation memory segments
      #   used for this text, sent when the request sets +:show_translation_memory_matches+; empty
      #   when none reached the translation.
      attr_reader :translation_memory_matches

      def initialize(glossary_ids: nil, skipped_translation_memories: nil,
                     translation_memory_search_capped: nil, translation_memory_matches: nil)
        @glossary_ids = glossary_ids
        @skipped_translation_memories = skipped_translation_memories
        @translation_memory_search_capped = translation_memory_search_capped
        @translation_memory_matches = translation_memory_matches
      end
    end
  end
end

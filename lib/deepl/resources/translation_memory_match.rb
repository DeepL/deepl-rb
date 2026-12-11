# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # A translation memory segment that was used for a translated text.
    class TranslationMemoryMatch
      # @return [String, nil] ID of the translation memory.
      attr_reader :translation_memory_id
      # @return [String, nil] ID of the segment in the translation memory.
      attr_reader :segment_id
      # @return [Float, nil] How closely the segment matched the source text, up to 100.
      attr_reader :match_score
      # @return [Array<DeepL::Resources::TextRange>, nil] Ranges of the translated text that come
      #   from the segment; +nil+ when the response does not contain them, as with +tag_handling+.
      attr_reader :text_ranges

      def initialize(translation_memory_id: nil, segment_id: nil, match_score: nil,
                     text_ranges: nil)
        @translation_memory_id = translation_memory_id
        @segment_id = segment_id
        @match_score = match_score
        @text_ranges = text_ranges
      end
    end
  end
end

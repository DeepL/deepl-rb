# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # A translation memory that was left out for a translated text.
    class SkippedTranslationMemory
      # @return [String, nil] ID of the translation memory.
      attr_reader :translation_memory_id
      # @return [String, nil] Why it was left out, e.g. +not_found+ or
      #   +language_pair_not_supported+.
      attr_reader :reason

      def initialize(translation_memory_id: nil, reason: nil)
        @translation_memory_id = translation_memory_id
        @reason = reason
      end
    end
  end
end

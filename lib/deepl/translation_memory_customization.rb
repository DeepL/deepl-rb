# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  ##
  # An entry of +DeepL::TranslationCustomizations#translation_memories+.
  class TranslationMemoryCustomization
    # @return [String, DeepL::Resources::TranslationMemory] Translation memory ID or object; sent
    #   as +id+.
    attr_reader :translation_memory
    # @return [Integer, nil] Match threshold; not sent when +nil+.
    attr_reader :threshold

    def initialize(translation_memory, threshold: nil)
      @translation_memory = translation_memory
      @threshold = threshold
    end
  end
end

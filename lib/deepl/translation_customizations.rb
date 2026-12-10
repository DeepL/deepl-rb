# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  ##
  # The +customizations+ option of +DeepL::Client#translate_text+. Only the fields that are set
  # are sent; field limits are checked by the API.
  class TranslationCustomizations
    # @return [Array<String, DeepL::Resources::Glossary, DeepL::Resources::MultilingualGlossary>,
    #   nil] Glossaries to apply, as IDs or objects; sent as +glossary_ids+.
    attr_reader :glossary_ids
    # @return [String, DeepL::Resources::StyleRule, nil] Style rule ID or object; sent as
    #   +style_rule_id+.
    attr_reader :style_rule
    # @return [Array<String>, String, nil] Custom instructions; a string is one instruction.
    attr_reader :custom_instructions
    # @return [Array<DeepL::TranslationMemoryCustomization>, nil] Translation memories to use.
    attr_reader :translation_memories
    # @return [Array<String, DeepL::Resources::ExampleDocument>, nil] Example documents to use,
    #   as IDs or objects; sent as +example_document_ids+.
    attr_reader :example_document_ids
    # @return [String, nil] What happens to a text when a glossary has no dictionary for its
    #   language pair (see +DeepL::Constants::OnNoMatch+); sent as given.
    attr_reader :on_no_match

    def initialize(glossary_ids: nil, style_rule: nil, custom_instructions: nil,
                   translation_memories: nil, example_document_ids: nil, on_no_match: nil)
      @glossary_ids = glossary_ids
      @style_rule = style_rule
      @custom_instructions = custom_instructions
      @translation_memories = translation_memories
      @example_document_ids = example_document_ids
      @on_no_match = on_no_match
    end
  end
end

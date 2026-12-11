# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE file.
# frozen_string_literal: true

require_relative 'offline_helper'

describe 'DeepL::Client#translate_text' do
  let(:translation_reply) { reply(translations: [{ text: 'Hallo' }]) }

  # Every translate request asks for the billed characters.
  def expect_body(body)
    stub_request(:post, url('/v2/translate'))
      .with(body: { show_billed_characters: true }.merge(body), headers: json_headers)
      .to_return(translation_reply)
  end

  it 'sends no source language for auto-detection' do
    expect_body(text: ['Hello'], target_lang: 'DE')
    api_client.translate_text('Hello', nil, 'DE')
  end

  it 'always sends show_billed_characters' do
    stub_request(:post, url('/v2/translate'))
      .with(body: { text: ['Hello'], source_lang: 'EN', target_lang: 'DE',
                    show_billed_characters: true })
      .to_return(translation_reply)

    api_client.translate_text('Hello', 'EN', 'DE')
  end

  it 'sends no options set to nil' do
    expect_body(text: ['Hello'], target_lang: 'DE')
    api_client.translate_text('Hello', nil, 'DE', formality: nil, 'context' => nil, glossary: nil,
                                                  translation_memory: nil,
                                                  translation_memory_threshold: nil)
  end

  it 'sends the source language and several texts' do
    stub_request(:post, url('/v2/translate'))
      .with(body: { text: %w[Hello Bye], source_lang: 'EN', target_lang: 'DE',
                    show_billed_characters: true })
      .to_return(reply(translations: [{ text: 'Hallo' }, { text: 'Tschüss' }]))

    expect(api_client.translate_text(%w[Hello Bye], 'EN', 'DE').map(&:class))
      .to eq([DeepL::Resources::Text] * 2)
  end

  it 'sends options given with string keys' do
    expect_body(text: ['Hello'], source_lang: 'EN', target_lang: 'DE', split_sentences: '1',
                formality: 'less')
    api_client.translate_text('Hello', 'EN', 'DE', 'formality' => 'less', 'split_sentences' => true)
  end

  describe 'options passed through unchanged' do
    {
      formality: 'prefer_more',
      tag_handling: 'xml',
      tag_handling_version: 'v2',
      context: 'A greeting',
      model_type: 'latency_optimized'
    }.each do |option, value|
      it "sends #{option}" do
        expect_body({ text: ['Hello'], source_lang: 'EN', target_lang: 'DE', option => value })
        api_client.translate_text('Hello', 'EN', 'DE', option => value)
      end
    end
  end

  describe 'option conversions' do
    { true => '1', false => '0', 'nonewlines' => 'nonewlines' }.each do |value, sent|
      it "sends split_sentences #{value.inspect} as #{sent.inspect}" do
        expect_body(text: ['a'], target_lang: 'DE', split_sentences: sent)
        api_client.translate_text('a', nil, 'DE', split_sentences: value)
      end
    end

    it 'converts split_sentences false given with a string key' do
      expect_body(text: ['a'], target_lang: 'DE', split_sentences: '0')
      api_client.translate_text('a', nil, 'DE', 'split_sentences' => false)
    end

    { '1' => true, '0' => false, true => true }.each do |value, sent|
      %i[preserve_formatting outline_detection].each do |option|
        it "sends #{option} #{value.inspect} as #{sent.inspect}" do
          expect_body({ text: ['a'], target_lang: 'DE', option => sent })
          api_client.translate_text('a', nil, 'DE', option => value)
        end
      end
    end

    it 'sends a custom_instructions string as one instruction' do
      expect_body(text: ['a'], target_lang: 'DE', custom_instructions: ['Be formal, and short'])
      api_client.translate_text('a', nil, 'DE', custom_instructions: 'Be formal, and short')
    end

    it 'sends a custom_instructions array unchanged' do
      expect_body(text: ['a'], target_lang: 'DE', custom_instructions: %w[x y])
      api_client.translate_text('a', nil, 'DE', custom_instructions: %w[x y])
    end

    %i[splitting_tags non_splitting_tags ignore_tags].each do |option|
      it "sends a comma separated #{option} string as an array" do
        expect_body({ text: ['a'], target_lang: 'DE', option => %w[x y] })
        api_client.translate_text('a', nil, 'DE', option => 'x,y')
      end

      it "sends a #{option} array unchanged" do
        expect_body({ text: ['a'], target_lang: 'DE', option => %w[x y] })
        api_client.translate_text('a', nil, 'DE', option => %w[x y])
      end
    end
  end

  describe 'style rules and translation memories' do
    let(:base) { { text: ['a'], source_lang: 'EN', target_lang: 'DE' } }

    it 'sends a style rule ID as style_id' do
      expect_body(base.merge(style_id: 's-1'))
      api_client.translate_text('a', 'EN', 'DE', style_rule: 's-1')
    end

    it 'sends the ID of a style rule object as style_id' do
      expect_body(base.merge(style_id: 's-2'))
      rule = DeepL::Resources::StyleRule.new({ 'style_id' => 's-2' }, nil, nil)
      api_client.translate_text('a', 'EN', 'DE', style_rule: rule)
    end

    it 'sends no style_id when the style rule is nil' do
      expect_body(base)
      api_client.translate_text('a', 'EN', 'DE', style_rule: nil)
    end

    it 'sends a style profile ID as style_profile_id' do
      expect_body(base.merge(style_profile_id: 'sp-1'))
      api_client.translate_text('a', 'EN', 'DE', style_profile: 'sp-1')
    end

    it 'sends the ID of a style profile object as style_profile_id' do
      expect_body(base.merge(style_profile_id: 'sp-2'))
      profile = DeepL::Resources::StyleProfile.new({ 'style_profile_id' => 'sp-2' }, nil, nil)
      api_client.translate_text('a', 'EN', 'DE', style_profile: profile)
    end

    it 'sends no style_profile_id when the option is not set' do
      expect_body(base)
      api_client.translate_text('a', 'EN', 'DE')
    end

    it 'sends no style_profile_id when the option is nil' do
      expect_body(base)
      api_client.translate_text('a', 'EN', 'DE', style_profile: nil)
    end

    it 'sends a translation memory ID with its threshold' do
      expect_body(base.merge(translation_memory_id: 'tm-1', translation_memory_threshold: 80))
      api_client.translate_text('a', 'EN', 'DE', translation_memory: 'tm-1',
                                                 translation_memory_threshold: 80)
    end

    it 'sends the ID of a translation memory object' do
      memory = DeepL::Resources::TranslationMemory.new({ 'translation_memory_id' => 'tm-2' },
                                                       nil, nil)
      expect_body(base.merge(translation_memory_id: 'tm-2'))
      api_client.translate_text('a', 'EN', 'DE', translation_memory: memory)
    end
  end

  describe 'show_translation_memory_matches' do
    let(:base) { { text: ['a'], source_lang: 'EN', target_lang: 'DE' } }

    it 'sends true and false as booleans' do
      [true, false].each do |value|
        expect_body(base.merge(translation_memory_id: 'tm-1',
                               show_translation_memory_matches: value))
        api_client.translate_text('a', 'EN', 'DE', translation_memory: 'tm-1',
                                                   show_translation_memory_matches: value)
      end
    end

    it 'sends nothing when the option is not set' do
      expect_body(base.merge(translation_memory_id: 'tm-1'))
      api_client.translate_text('a', 'EN', 'DE', translation_memory: 'tm-1')
    end

    it 'is sent with customizations and with a style profile without a conflict' do
      expect_body(base.merge(customizations: { translation_memories: [{ id: 'tm-1' }] },
                             show_translation_memory_matches: true))
      customizations = DeepL::TranslationCustomizations.new(
        translation_memories: [DeepL::TranslationMemoryCustomization.new('tm-1')]
      )
      api_client.translate_text('a', 'EN', 'DE', customizations: customizations,
                                                 show_translation_memory_matches: true)
      expect_body(base.merge(style_profile_id: 'sp-1', show_translation_memory_matches: true))
      api_client.translate_text('a', 'EN', 'DE', style_profile: 'sp-1',
                                                 show_translation_memory_matches: true)
    end
  end

  describe 'glossary' do
    let(:base) { { text: ['a'], source_lang: 'EN', target_lang: 'DE' } }

    it 'sends a glossary ID as glossary_id' do
      expect_body(base.merge(glossary_id: 'g-1'))
      api_client.translate_text('a', 'EN', 'DE', glossary: 'g-1')
    end

    it 'sends the ID of a glossary or multilingual glossary object as glossary_id' do
      glossary = DeepL::Resources::Glossary.new({ 'glossary_id' => 'g-2' }, nil, nil)
      multilingual = DeepL::Resources::MultilingualGlossary.new({ 'glossary_id' => 'g-3' }, nil,
                                                                nil)
      expect_body(base.merge(glossary_id: 'g-2'))
      expect_body(base.merge(glossary_id: 'g-3'))

      api_client.translate_text('a', 'EN', 'DE', glossary: glossary)

      api_client.translate_text('a', 'EN', 'DE', 'glossary' => multilingual)
    end

    it 'raises ArgumentError together with glossary_ids' do
      expect { api_client.translate_text('a', 'EN', 'DE', glossary: 'g-1', glossary_ids: ['g-2']) }
        .to raise_error(ArgumentError, /together with the `glossary` option/)
    end
  end

  describe 'result' do
    def stub_translation(translation)
      stub_request(:post, url('/v2/translate')).to_return(reply(translations: [translation]))
    end

    it 'parses billed_characters and tag_handling_version' do
      stub_translation(text: 'Hallo', detected_source_language: 'EN', billed_characters: 5,
                       tag_handling_version: 'v2')

      result = api_client.translate_text('Hello', nil, 'DE', tag_handling: 'xml')
      expect([result.billed_characters, result.tag_handling_version]).to eq([5, 'v2'])
    end

    it 'leaves malformed or missing fields nil and keeps the other fields' do
      stub_translation(text: 'Hallo', detected_source_language: 'EN', billed_characters: 'five',
                       tag_handling_version: 2)

      result = api_client.translate_text('Hello', nil, 'DE')
      expect([result.text, result.detected_source_language, result.billed_characters,
              result.tag_handling_version]).to eq(['Hallo', 'EN', nil, nil])
    end

    def stub_translations(*customizations)
      translations = customizations.each_with_index.map do |value, index|
        translation = { text: "T#{index}", detected_source_language: 'EN',
                        billed_characters: index }
        value == :absent ? translation : translation.merge(customizations: value)
      end
      stub_request(:post, url('/v2/translate')).to_return(reply(translations: translations))
    end

    def customizations_values(result)
      customizations = result.customizations
      [customizations.glossary_ids, customizations.skipped_translation_memories,
       customizations.translation_memory_search_capped]
    end

    it 'parses the customizations of each text' do
      skipped = { translation_memory_id: 'tm-1', reason: 'not_found' }
      stub_translations({ glossary_ids: ['g-1'], skipped_translation_memories: [skipped],
                          translation_memory_search_capped: true }, { glossary_ids: [] })

      first, second = api_client.translate_text(%w[a b], 'EN', 'DE')
      entries = first.customizations.skipped_translation_memories
      expect(customizations_values(first).values_at(0, 2)).to eq([['g-1'], true])
      expect(entries.map { [_1.translation_memory_id, _1.reason] }).to eq([%w[tm-1 not_found]])
      expect(customizations_values(second)).to eq([[], nil, nil])
    end

    it 'leaves missing customizations fields nil and keeps the other fields' do
      stub_translations(:absent, {}, { skipped_translation_memories: [{}] })

      results = api_client.translate_text(%w[a b c], 'EN', 'DE')
      expect(results.map { [_1.text, _1.detected_source_language, _1.billed_characters] })
        .to eq([['T0', 'EN', 0], ['T1', 'EN', 1], ['T2', 'EN', 2]])
      expect(results[0].customizations).to be_nil
      expect(customizations_values(results[1])).to eq([nil, nil, nil])
      entry = results[2].customizations.skipped_translation_memories.first
      expect([entry.translation_memory_id, entry.reason]).to eq([nil, nil])
    end

    def match_values(match)
      [match.translation_memory_id, match.segment_id, match.match_score,
       match.text_ranges&.map { [_1.start, _1.end] }]
    end

    def full_match
      { translation_memory_id: 'tm-1', segment_id: 'seg-1', match_score: 87.5,
        text_ranges: [{ start: 0, end: 5 }, { start: 7, end: 12 }], unknown: 1 }
    end

    it 'parses translation_memory_matches' do
      without_ranges = { translation_memory_id: 'tm-2', segment_id: 'seg-2', match_score: 100 }
      stub_translations({ translation_memory_matches: [full_match] },
                        { translation_memory_matches: [without_ranges] },
                        { translation_memory_matches: [] }, { glossary_ids: [] })

      matches = api_client.translate_text(%w[a b c d], 'EN', 'DE')
                          .map { _1.customizations.translation_memory_matches }
      expect(match_values(matches[0].first)).to eq(['tm-1', 'seg-1', 87.5, [[0, 5], [7, 12]]])
      expect(match_values(matches[1].first)).to eq(['tm-2', 'seg-2', 100.0, nil])
      expect(matches[2..]).to eq([[], nil])
    end
  end

  describe 'glossary_ids' do
    let(:base) { { text: ['a'], source_lang: 'EN', target_lang: 'DE' } }

    it 'sends glossary IDs, glossary objects and multilingual glossary objects as IDs' do
      glossary = DeepL::Resources::Glossary.new({ 'glossary_id' => 'g-2' }, nil, nil)
      multilingual = DeepL::Resources::MultilingualGlossary.new({ 'glossary_id' => 'g-3' }, nil,
                                                                nil)
      expect_body(base.merge(glossary_ids: %w[g-1 g-2 g-3]))

      api_client.translate_text('a', 'EN', 'DE', glossary_ids: ['g-1', glossary, multilingual])
    end

    it 'sends glossary_ids without a source language' do
      expect_body(text: ['a'], target_lang: 'DE', glossary_ids: ['g-1'])

      api_client.translate_text('a', nil, 'DE', glossary_ids: ['g-1'])
    end

    it 'raises ArgumentError for more than 5 glossaries' do
      expect { api_client.translate_text('a', 'EN', 'DE', glossary_ids: %w[1 2 3 4 5 6]) }
        .to raise_error(ArgumentError, /maximum of 5/)
    end
  end

  describe 'extra_body_parameters' do
    it 'keeps the type of each value' do
      extra = { flag: true, off: false, count: 42, label: 'x', list: [1, 'a'], nested: { a: 1 } }
      expect_body({ text: ['a'], target_lang: 'DE' }.merge(extra))

      api_client.translate_text('a', nil, 'DE', extra_body_parameters: extra)
    end

    it 'adds new parameters and overrides built-in ones' do
      expect_body(text: ['a'], target_lang: 'FR', beta_feature: 'on')
      api_client.translate_text('a', nil, 'DE', extra_body_parameters: { target_lang: 'FR',
                                                                         beta_feature: 'on' })
    end

    it 'overrides an option of the same name' do
      expect_body(text: ['a'], target_lang: 'DE', formality: 'more')
      api_client.translate_text('a', nil, 'DE', formality: 'less',
                                                extra_body_parameters: { formality: 'more' })
    end

    it 'replaces a built-in parameter given with a string key instead of sending it twice' do
      stub_request(:post, url('/v2/translate'))
        .with { |request| request.body.scan('"target_lang"').size == 1 }
        .to_return(translation_reply)

      api_client.translate_text('a', nil, 'DE', extra_body_parameters: { 'target_lang' => 'FR' })
    end
  end

  describe 'customizations' do
    let(:base) { { text: ['a'], source_lang: 'EN', target_lang: 'DE' } }

    it 'sends every field, with references as IDs and as resource objects' do # rubocop:disable RSpec/ExampleLength
      glossary = DeepL::Resources::Glossary.new({ 'glossary_id' => 'g-2' }, nil, nil)
      multilingual = DeepL::Resources::MultilingualGlossary.new({ 'glossary_id' => 'g-3' }, nil,
                                                                nil)
      rule = DeepL::Resources::StyleRule.new({ 'style_id' => 's-1' }, nil, nil)
      memory = DeepL::Resources::TranslationMemory.new({ 'translation_memory_id' => 'tm-2' },
                                                       nil, nil)
      expect_body(base.merge(customizations: {
                               glossary_ids: %w[g-1 g-2 g-3], style_rule_id: 's-1',
                               custom_instructions: %w[x y],
                               translation_memories: [{ id: 'tm-1', threshold: 80 },
                                                      { id: 'tm-2' }],
                               example_document_ids: ['ed-1'], on_no_match: 'skip'
                             }))

      customizations = DeepL::TranslationCustomizations.new(
        glossary_ids: ['g-1', glossary, multilingual], style_rule: rule,
        custom_instructions: %w[x y],
        translation_memories: [DeepL::TranslationMemoryCustomization.new('tm-1', threshold: 80),
                               DeepL::TranslationMemoryCustomization.new(memory)],
        example_document_ids: ['ed-1'], on_no_match: DeepL::Constants::OnNoMatch::SKIP
      )
      api_client.translate_text('a', 'EN', 'DE', customizations: customizations)
    end

    it 'sends a style rule ID and only the set fields' do
      expect_body(base.merge(customizations: { style_rule_id: 's-1', custom_instructions: ['x'] }))
      customizations = DeepL::TranslationCustomizations.new(style_rule: 's-1',
                                                            custom_instructions: ['x'])
      api_client.translate_text('a', 'EN', 'DE', customizations: customizations)
    end

    it 'sends an ExampleDocument in example_document_ids as its ID' do
      document = DeepL::Resources::ExampleDocument.new({ 'example_document_id' => 'ed-2' }, nil,
                                                       nil)
      expect_body(base.merge(customizations: { example_document_ids: ['ed-2'] }))
      customizations = DeepL::TranslationCustomizations.new(example_document_ids: [document])
      api_client.translate_text('a', 'EN', 'DE', customizations: customizations)
    end

    it 'sends only custom_instructions when only they are set' do
      expect_body(base.merge(customizations: { custom_instructions: ['Be formal'] }))
      customizations = DeepL::TranslationCustomizations.new(custom_instructions: ['Be formal'])
      api_client.translate_text('a', 'EN', 'DE', customizations: customizations)
    end

    it 'sends an empty object as {}' do
      expect_body(base.merge(customizations: {}))
      api_client.translate_text('a', 'EN', 'DE',
                                customizations: DeepL::TranslationCustomizations.new)
    end

    %i[glossary glossary_ids style_rule style_profile translation_memory
       translation_memory_threshold custom_instructions].each do |option|
      it "raises CustomizationsConflictError together with #{option} without sending a request" do
        expect do
          api_client.translate_text('a', 'EN', 'DE', option => ['x'],
                                                     customizations: DeepL::TranslationCustomizations.new)
        end.to raise_error(DeepL::Exceptions::CustomizationsConflictError,
                           "Specify either #{option} or customizations, not both.")
        expect(DeepL::Exceptions::CustomizationsConflictError.ancestors).to include(ArgumentError)
      end
    end

    it 'raises ArgumentError for a customizations value of another type' do
      expect { api_client.translate_text('a', 'EN', 'DE', customizations: {}) }
        .to raise_error(ArgumentError, /DeepL::TranslationCustomizations/)
    end
  end

  describe 'deprecated options' do
    around do |example|
      enabled = Warning[:deprecated]
      Warning[:deprecated] = true
      example.run
    ensure
      Warning[:deprecated] = enabled
    end

    { glossary: 'g-1', glossary_ids: ['g-1'], style_rule: 's-1', translation_memory: 'tm-1',
      translation_memory_threshold: 80, custom_instructions: ['x'] }.each do |option, value|
      it "warns once that #{option} is deprecated" do
        options = { option => value }
        options[:translation_memory] = 'tm-1' if option == :translation_memory_threshold
        stub_request(:post, url('/v2/translate')).to_return(translation_reply)
        DeepL::Deprecation.instance_variable_get(:@warned).clear
        message = "[DEPRECATION] The #{option} option is deprecated, use customizations instead."
        allow(Warning).to receive(:warn)
        expect(Warning).to receive(:warn)
          .with(a_string_including(message), category: :deprecated).once

        2.times { api_client.translate_text('a', 'EN', 'DE', **options) }
      end
    end
  end

  describe 'argument checks' do
    [[''], [[]], [['a', '']]].each do |args|
      it "raise ArgumentError for the text #{args.first.inspect} without sending a request" do
        expect { api_client.translate_text(args.first, nil, 'DE') }
          .to raise_error(ArgumentError, /non-empty/)
      end
    end

    it 'raise ArgumentError for an empty target_lang or source_lang without sending a request' do
      expect { api_client.translate_text('a', nil, '') }.to raise_error(ArgumentError, /target/)
      expect { api_client.translate_text('a', nil, nil) }.to raise_error(ArgumentError, /target/)
      expect { api_client.translate_text('a', '', 'DE') }.to raise_error(ArgumentError, /source/)
    end

    [[{}, 80, /requires/],
     [{ translation_memory: 'tm-1' }, 101, /0 to 100/]].each do |tm, threshold, message|
      it "raise ArgumentError for the threshold #{threshold.inspect} with #{tm.inspect}" do
        expect do
          api_client.translate_text('a', nil, 'DE', translation_memory_threshold: threshold, **tm)
        end.to raise_error(ArgumentError, message)
      end
    end

    { glossary: DeepL::Resources::Glossary, style_rule: DeepL::Resources::StyleRule,
      style_profile: DeepL::Resources::StyleProfile,
      translation_memory: DeepL::Resources::TranslationMemory }.each do |option, type|
      it "raise ArgumentError for an empty #{option} ID or a #{type} without its ID" do
        ['', type.new({}, nil, nil)].each do |value|
          expect { api_client.translate_text('a', 'EN', 'DE', option => value) }
            .to raise_error(ArgumentError, /`#{option}` must be a non-empty ID/)
        end
      end
    end

    it 'raise ArgumentError for an empty glossary_ids entry or one without its ID' do
      ['', DeepL::Resources::MultilingualGlossary.new({}, nil, nil)].each do |entry|
        expect { api_client.translate_text('a', 'EN', 'DE', glossary_ids: ['g-1', entry]) }
          .to raise_error(ArgumentError, /entry of `glossary_ids` must be a non-empty ID/)
      end
    end
  end
end

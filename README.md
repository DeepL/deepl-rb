[![Gem Version](https://badge.fury.io/rb/deepl-rb.svg)](https://badge.fury.io/rb/deepl-rb)

# DeepL Ruby Library

The [DeepL API](https://developers.deepl.com/docs/api-reference/translate) is a language translation API that allows other computer programs to send texts and documents to DeepL's servers and receive high-quality translations. This opens a whole universe of opportunities for developers: any translation product you can imagine can now be built on top of DeepL's best-in-class translation technology.

The DeepL Ruby library offers a convenient way for applications written in Ruby to interact with the DeepL API. We intend to support all API functions with the library, though support for new features may be added to the library after they’re added to the API.

## Getting an authentication key

To use the DeepL Ruby Library, you'll need an API authentication key. To get a key, [please create an account here](https://www.deepl.com/pro?utm_source=github&utm_medium=github-ruby-readme#developer). With a DeepL API Free account you can translate up to 500,000 characters/month for free.

## Installation

Requires Ruby 3.0 and later.

Install this gem with

```sh
gem install deepl-rb
# Load it in your ruby file using `require 'deepl'`
```

Or add it to your Gemfile:

```rb
gem 'deepl-rb', require: 'deepl'
```

### Upgrading

Upgrading from version 3? Read [Upgrading to 4.0.0](upgrading_to_v4.md) for the removed
module-level API, the stricter argument checks and the other breaking changes.

## Usage

### Creating a client

Create a `DeepL::Client` with your authentication key. Each client owns its configuration and
HTTP connections, so several clients with different keys or options can be used side by side.
The client reads no environment variables:

```rb
client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'))
```

A client is thread-safe: one client can serve concurrent requests from several threads, for
example in Sidekiq or SolidQueue workers. Each thread uses its own connection.

`DeepL::Client.new` accepts these keyword arguments:

| Option | Default | Description |
| ------ | ------- | ----------- |
| `server_url:` | `https://api-free.deepl.com` for Free keys (ending in `:fx`), else `https://api.deepl.com` | Base URL of the DeepL API: an absolute `http` or `https` URL with a host. A port and a path prefix are kept, trailing slashes are removed. Any other value raises `ArgumentError`. |
| `headers:` | `{}` | HTTP headers sent with every DeepL API request. A header of the same name, in any casing, replaces the library's, `Authorization` and `User-Agent` included, except `Content-Type`, `Content-Length`, `Transfer-Encoding` and `Host`. Pre-signed storage URLs get only the `User-Agent`. |
| `max_retries:` | `5` | Retries after the first attempt, for HTTP 429, any 5xx and transient network failures. Requests that create a resource (glossaries, spoken terms, style rule lists and custom instructions, style profiles, document uploads, translation memory import and export jobs, example document import jobs) are retried only after HTTP 429 and transient network failures while connecting, such as DNS resolution errors, refused connections, unreachable hosts or networks, connection timeouts and resets during the TLS or proxy handshake, when the API cannot have processed them, so that a retry cannot create a second resource. |
| `timeout:` | `10` | Timeout of each attempt in seconds. A longer backoff interval takes precedence. |
| `proxy:` | none | Proxy URL (`http://` or `https://`) as a String or `URI`, e.g. `http://user:password@proxy.example:8080`, or a hash with `proxy_addr` and `proxy_port`. Any other value raises `ArgumentError`. |
| `send_platform_info:` | `true` | Adds the OS and Ruby versions to the `User-Agent`. |
| `app_info:` | none | A `DeepL::AppInfo` or a hash with `app_name` and `app_version`, added to the `User-Agent`. |
| `http_client_options:` | none | A `DeepL::HTTPClientOptions` with proxy, certificate, SSL verification and per-phase timeouts. Its timeouts take precedence over `timeout:`. |
| `logger:` | none | Logger for requests and retries, see [Logging](#logging). |

A keyword argument given as `nil` takes its default, like an omitted one.
The authentication key is trimmed; an empty key raises `ArgumentError`.
`DeepL::Client.free_account_auth_key?(key)` returns whether a key is a DeepL API Free key.

`DeepL::Client` offers text translation (`translate_text`, see [Translate](#translate)),
document translation (`translate_document` and its steps, see
[Translate documents](#translate-documents)), rephrasing and correction (`rephrase_text` and
`correct_text`, see [Rephrase Text](#rephrase-text) and [Correct Text](#correct-text)),
glossaries (see [Glossaries](#glossaries) and [Multilingual glossaries](#multilingual-glossaries)),
spoken terms (see
[Spoken terms](#spoken-terms)), style rules (see [Style Rules](#style-rules)), style profiles
(see [Style profiles](#style-profiles)), translation memories (see
[Translation Memories](#translation-memories)), example documents (see
[Example documents](#example-documents)) and usage (`get_usage`, see
[Monitor usage](#monitor-usage)).

The module-level API of version 3 (`DeepL.configure`, `DeepL.translate`, `DeepL.glossaries`,
...) has been removed, see [Migrating from the module-level API](#migrating-from-the-module-level-api).

### Migrating from the module-level API

Version 4 removes the module-level API of version 3, deprecated in 3.10.0. Create a
`DeepL::Client` and call its methods instead:

| Module-level API (removed) | `DeepL::Client` |
| -------------------------- | --------------- |
| `DeepL.configure`, `DeepL.configuration` | `DeepL::Client.new(auth_key, server_url:, headers:, max_retries:, timeout:, ...)` |
| `DeepL.translate` | `translate_text` |
| `DeepL.rephrase` | `rephrase_text` (`writing_style:` and `tone:` are keywords) |
| `DeepL.usage` | `get_usage` |
| `DeepL.languages(type:)` | `get_source_languages` / `get_target_languages` |
| `DeepL.document.*` | `translate_document`, `translate_document_upload`, `translate_document_get_status`, `translate_document_wait_until_done`, `translate_document_download` |
| `DeepL.glossaries` | `create_glossary`, `create_glossary_from_csv`, `list_glossaries`, `get_glossary`, `get_glossary_entries`, `delete_glossary`, `get_glossary_languages` |
| `DeepL.style_rules` | the style rule methods (`get_all_style_rules`, `create_style_rule`, ...) |
| `DeepL.translation_memories` | the translation memory methods (`list_translation_memories`, ...) |
| `DeepL.with_session`, `DeepL.http_client`, `DeepL.api` | the `proxy:` and `http_client_options:` options |
| per-call `additional_headers` | the `headers:` option |
| `config.user_agent` | `app_info:`, `send_platform_info:` or a `User-Agent` in `headers:` |

`DeepL::Client` reads no environment variables: pass the key (and the server URL, if needed)
yourself. Its behaviour differs from the removed API: network failures raise
`DeepL::Exceptions::ConnectionError` with the original error as `cause`; the timeout of each
attempt defaults to 10 seconds instead of 60; an array of texts always returns an array;
`translate_document` returns the final status; the delete methods return `nil`; and
`supports_formality?` returns `nil` for a source language instead of raising.

### Available languages

`get_source_languages` and `get_target_languages` of `DeepL::Client` return the languages that
can be translated from and into, as `DeepL::Resources::Language` objects with upper-case codes:

```rb
languages = client.get_source_languages

puts languages.first.class
# => DeepL::Resources::Language
puts "#{languages.first.code} -> #{languages.first.name}"
# => "ES -> Spanish"

german = client.get_target_languages.find { |language| language.code == 'DE' }
puts german.supports_formality?
# => true
```

`supports_formality?` is `true` or `false` for target languages and `nil` for source languages.

All languages are also defined on the
[official API documentation](https://developers.deepl.com/docs/api-reference/translate).

#### Languages per resource

`get_languages_for_resource` returns the languages supported by a given API resource, with
source/target usability and per-feature support. The language codes are returned as the API sends
them (`de`, `en-GB`). The resources are defined in `DeepL::Constants::LanguageResourceName`
(`TRANSLATE_TEXT`, `TRANSLATE_DOCUMENT`, `GLOSSARY`, `VOICE`, `WRITE`, `STYLE_RULES`,
`TRANSLATION_MEMORY`). Pass `include:` with one value or an array of values from
`DeepL::Constants::LanguageInclude` (`BETA`, `EXTERNAL`) to also list beta languages and features
or features that rely on third-party providers. Other strings are sent unchanged, for both the
resource and `include:`.

```rb
languages = client.get_languages_for_resource(
  DeepL::Constants::LanguageResourceName::TRANSLATE_TEXT,
  include: [DeepL::Constants::LanguageInclude::BETA]
)

german = languages.find { |language| language.code == 'de' }
puts german.usable_as_target?
# => true
puts german.supports?(:formality)
# => true
puts german.features['formality'].status
# => "stable"
```

`get_language_resources` lists every resource with its `name` and features, and whether a
feature must be supported by the source language, the target language, or both:

```rb
translate_text = client.get_language_resources.find { |resource| resource.name == 'translate_text' }
formality = translate_text.features['formality']
puts formality.needs_source_support?
# => false
puts formality.needs_target_support?
# => true
```

### Translate

To translate a simple text, use the `translate_text` method of `DeepL::Client`:

```rb
translation = client.translate_text 'This is my text', 'EN', 'ES'

puts translation.class
# => DeepL::Resources::Text
puts translation.text
# => 'Este es mi texto'
puts translation.billed_characters
# => 15
```

Each result has `text`, `detected_source_language`, `billed_characters` (the characters
billed for the text; the library always asks the API for it), `model_type_used` and
`tag_handling_version` (the tag handling version the API used, when tag handling was
requested) and `customizations` (see [Customizations](#customizations)). A field the response
does not contain is `nil`.

An empty text (an empty string, an empty array or an array with an empty string), an empty
`target_lang` and an empty `source_lang` (pass `nil` to detect the source language) raise
`ArgumentError` before anything is sent.

Enable auto-detect source language by skipping the source language with `nil`:

```rb
translation = client.translate_text 'This is my text', nil, 'ES'

puts translation.detected_source_language
# => 'EN'
```

Translate a list of texts by passing an array as an argument. An array, also one with a
single text, returns an array of results:

```rb
texts = ['Sample text', 'Another text']
translations = client.translate_text texts, 'EN', 'ES'

puts translations.class
# => Array
puts translations.first.class
# => DeepL::Resources::Text
```

Options are passed as keyword arguments; an option set to `nil` is not sent. You can use
options like `tag_handling`, `split_sentences`, `non_splitting_tags` or `ignore_tags`:

```rb
translation = client.translate_text '<p>A sample</p>', 'EN', 'ES',
                                    tag_handling: 'xml', split_sentences: false,
                                    non_splitting_tags: 'h1', ignore_tags: %w[code pre]

puts translation.text
# => "<p>Una muestra</p>"
```

To specify which version of the tag handling algorithm to use, you can use the `tag_handling_version` parameter:

```rb
translation = client.translate_text '<p>A sample</p>', 'EN', 'ES',
                                    tag_handling: 'xml',
                                    tag_handling_version: DeepL::Constants::TagHandlingVersion::V2

puts translation.text
# => "<p>Una muestra</p>"
puts translation.tag_handling_version
# => "v2"
```

The available values are `'v1'` and `'v2'` (`DeepL::Constants::TagHandlingVersion::V1` and
`V2`); other strings are sent as given.

To translate with context, simply supply the `context` parameter:

```rb
translation = client.translate_text 'That is hot!', 'EN', 'ES',
                                    context: 'He did not like the jalapenos in his meal.'

puts translation.text
# => "¡Eso es picante!"
```

To specify a type of translation model to use, you can use the `model_type` option:

```rb
translation = client.translate_text 'That is hot!', 'EN', 'DE',
                                    model_type: 'quality_optimized'
```

This would use next-gen translation models for the translation. The available values are

- `'quality_optimized'`: use a translation model that maximizes translation quality, at the
  cost of response time. This option may be unavailable for some language pairs.
- `'prefer_quality_optimized'`: use the highest-quality translation model for the given
  language pair.
- `'latency_optimized'`: use a translation model that minimizes response time, at the cost
  of translation quality.

#### Customizations

Glossaries, a style rule, custom instructions, translation memories and example documents are
passed to `translate_text` in the `customizations` option, a
`DeepL::TranslationCustomizations`. Only the fields you set are sent:

```rb
customizations = DeepL::TranslationCustomizations.new(
  glossary_ids: ['aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e', glossary],
  style_rule: 'dca2e053-8ae5-45e6-a0d2-881156e7f4e4',
  custom_instructions: ['Use informal language', 'Be concise'],
  translation_memories: [DeepL::TranslationMemoryCustomization.new('YOUR_TM_ID', threshold: 80)],
  example_document_ids: ['YOUR_EXAMPLE_DOCUMENT_ID'],
  on_no_match: DeepL::Constants::OnNoMatch::SKIP
)
translation = client.translate_text 'Hello, world!', 'EN', 'DE', customizations: customizations

puts translation.customizations&.glossary_ids
```

- `glossary_ids`: glossary IDs, `Glossary` or `MultilingualGlossary` objects.
- `style_rule`: a style rule ID or a `StyleRule` object.
- `custom_instructions`: an array of instructions; a single string is sent as one instruction,
  commas included. Up to 10 instructions of up to 300 characters; the target language must be
  `de`, `en`, `es`, `fr`, `it`, `ja`, `ko`, `zh` or any variants. Custom instructions
  automatically use `quality_optimized` models and cannot be combined with
  `model_type: 'latency_optimized'`.
- `translation_memories`: `DeepL::TranslationMemoryCustomization` entries, each a translation
  memory ID or `TranslationMemory` object and an optional `threshold:`. One threshold applies to
  all translation memories: set it on the first entry or give every entry the same value.
- `example_document_ids`: example document IDs or `ExampleDocument` objects (see
  [Example documents](#example-documents)).
- `on_no_match`: what happens to a text when a glossary has no dictionary for its language pair:
  `DeepL::Constants::OnNoMatch::FAIL` (the API default) rejects the request,
  `DeepL::Constants::OnNoMatch::SKIP` translates it without that glossary. Any other string is
  sent as given.

The API checks the limits of these fields. `customizations` cannot be combined with
`glossary`, `glossary_ids`, `style_rule`, `style_profile`, `translation_memory`,
`translation_memory_threshold` or `custom_instructions`; such a call raises
`DeepL::Exceptions::CustomizationsConflictError` (an `ArgumentError`) naming the option before
anything is sent.

Each result's `customizations` is a `DeepL::Resources::TextResultCustomizations`, or `nil` when
the response has none, with `glossary_ids` (the glossaries applied to this text; empty when every
glossary was skipped), `skipped_translation_memories` (`DeepL::Resources::SkippedTranslationMemory`
objects with `translation_memory_id` and `reason`), `translation_memory_search_capped` and
`translation_memory_matches` (see below). Any field the response does not contain is `nil`.

With `show_translation_memory_matches: true`, each result's `customizations.translation_memory_matches`
lists the translation memory segments used for that text (empty when none reached the
translation): `DeepL::Resources::TranslationMemoryMatch` objects with `translation_memory_id`,
`segment_id`, `match_score` (a Float up to 100) and `text_ranges`, the
`DeepL::Resources::TextRange` objects (`start`, `end`) of the translated text that come from the
segment, as character indexes: `text[range.start...range.end]`. `text_ranges` is `nil` with
`tag_handling`. The request needs a translation memory (in `customizations`, through
`style_profile` or the deprecated `translation_memory`), otherwise the API rejects it; the option
can be combined with `customizations`.

```rb
memory = DeepL::TranslationMemoryCustomization.new('YOUR_TM_ID')
translation = client.translate_text(
  'Hello, world!', 'EN', 'DE',
  customizations: DeepL::TranslationCustomizations.new(translation_memories: [memory]),
  show_translation_memory_matches: true
)
translation.customizations.translation_memory_matches.each do |match|
  puts match.segment_id, match.match_score
  match.text_ranges&.each { |range| puts translation.text[range.start...range.end] }
end
```

The text translation options `glossary`, `glossary_ids`, `style_rule`, `translation_memory`,
`translation_memory_threshold` and `custom_instructions` are deprecated in favour of
`customizations`; they keep working until the next major version. With Ruby's deprecation
warnings on (`ruby -W:deprecated`), the first use of each prints a warning.

The following parameters will be automatically converted:

| Parameter             | Conversion
| --------------------- | ---------------
| `preserve_formatting` | Converts `false` to `'0'` and `true` to `'1'`
| `split_sentences`     | Converts `false` to `'0'` and `true` to `'1'`
| `outline_detection`   | Converts `false` to `'0'` and `true` to `'1'`
| `splitting_tags`      | Converts arrays to strings joining by commas
| `non_splitting_tags`  | Converts arrays to strings joining by commas
| `ignore_tags`         | Converts arrays to strings joining by commas
| `formality`           | No conversion applied
| `customizations`      | A `DeepL::TranslationCustomizations`, sent as a JSON object with only its set fields (see [Customizations](#customizations))
| `glossary`            | Deprecated, use `customizations`. A glossary ID string, a `Glossary` or a `MultilingualGlossary` object, sent as `glossary_id` (see [Glossaries](#glossaries)); an empty ID or an object without its ID raises `ArgumentError`
| `style_rule`          | Deprecated, use `customizations`. No conversion applied (can be a string ID or a StyleRule object); an empty ID or an object without its ID raises `ArgumentError`
| `style_profile`       | No conversion applied (can be a string ID or a StyleProfile object, see [Style profiles](#style-profiles)); an empty ID or an object without its ID raises `ArgumentError`
| `translation_memory`  | Deprecated, use `customizations`. No conversion applied (can be a string ID or a TranslationMemory object); an empty ID or an object without its ID raises `ArgumentError`
| `translation_memory_threshold` | Deprecated, use `customizations`. No conversion applied (integer 0-100, recommended minimum 75); requires `translation_memory`, otherwise `ArgumentError`
| `show_translation_memory_matches` | `true`/`false` (also `'1'`/`'0'`), sent as a boolean; `true` returns the translation memory segments used in each result's `customizations.translation_memory_matches`
| `context`             | No conversion applied
| `custom_instructions` | Deprecated, use `customizations`. An array of strings; a string is sent as a one-element array
| `tag_handling`        | No conversion applied (`DeepL::Constants::TagHandling`)
| `tag_handling_version` | No conversion applied (`DeepL::Constants::TagHandlingVersion`)
| `model_type`          | No conversion applied (`DeepL::Constants::ModelType`)
| `extra_body_parameters` | Hash of extra parameters to pass in the body of the HTTP request. Can be used to access beta features, or to override built-in parameters for testing purposes. Extra parameters can override keys explicitly set by the client.

`show_billed_characters: true` is always sent.

Every method accepts only the options it documents. Any other option, also a misspelled one,
raises `ArgumentError` naming it before a request is sent. To send a field the library does not
model, add it to `extra_body_parameters`; every method that takes options accepts it.

### Rephrase Text

To rephrase or improve text, including changing the writing style or tone of the text, use
the `rephrase_text` method of `DeepL::Client`:

```rb
rephrased_text = client.rephrase_text 'you will acquire new rephrased text', 'EN'

puts rephrased_text.class
# => DeepL::Resources::Text
puts rephrased_text.text
# => 'You get new rephrased text.'
puts rephrased_text.detected_source_language
# => 'en'
puts rephrased_text.target_language
# => 'en-US'
```

As with `translate_text`, the text can be a string or an array of strings: a string returns a
`DeepL::Resources::Text`, an array returns an array of them (also for an array with one
element). The target language is optional. Empty text raises `ArgumentError`.

Use the `writing_style:` or `tone:` keyword to choose the writing style or tone of the
rephrased text (`DeepL::Constants::WritingStyle` and `DeepL::Constants::Tone` list the values;
any string is sent as given). `extra_body_parameters:` is a hash added to the request body
last; it replaces fields of the same name.

```rb
rephrased_text = client.rephrase_text 'you will acquire new rephrased text', 'EN',
                                      writing_style: 'casual'

puts rephrased_text.text
# => 'You'll get new, rephrased text.'
```

```rb
rephrased_text = client.rephrase_text 'you will acquire new rephrased text', 'EN',
                                      tone: DeepL::Constants::Tone::FRIENDLY

puts rephrased_text.text
# => 'You'll get to enjoy new, rephrased text!'
```

### Correct Text

To fix grammar, spelling and punctuation, use the `correct_text` method of `DeepL::Client`.
It accepts a string or an array of strings, plus an optional target language and
`extra_body_parameters:`:

```ruby
corrected = client.correct_text 'I has a apple.', 'en-US'
puts corrected.text
# => 'It has an apple.'
puts corrected.target_language
# => 'en-US'
```

A string returns a `DeepL::Resources::Text`; an array returns an array of them (also for an
array with one element). Empty text raises `ArgumentError`. It raises
`DeepL::Exceptions::Error` if the response contains fewer improvements than texts were sent.

### Glossaries

A v2 glossary holds the entries of one language pair. To create one, call `create_glossary`
with a name, the source and target languages and the entries, a hash of source term to target
term (source/target pairs or a TSV string work too). Glossaries are not regional: `EN-GB` is
sent as `EN`. The entries are sent as TSV; each term is stripped of surrounding whitespace, and
an empty term, one with a control character or a source term that appears twice raises
`DeepL::Exceptions::ValidationError`, an `ArgumentError`, before anything is sent. An empty name,
no entries, or a `nil` or empty `source_lang` or `target_lang` raise `ArgumentError`:

```rb
glossary = client.create_glossary('My Glossary', 'EN', 'ES',
                                  { 'Hello World' => 'Hola Tierra', 'car' => 'auto' })

puts glossary.class
# => DeepL::Resources::Glossary
puts glossary.id
# => 'aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e'
puts glossary.entry_count
# => 2
```

`create_glossary_from_csv` creates a glossary from CSV content (a string or an IO), for example
a file downloaded from the DeepL website; the content is sent as given:

```rb
glossary = client.create_glossary_from_csv('My Glossary', 'EN', 'ES', File.open('entries.csv'))
```

Every method that takes a glossary accepts its ID or a `DeepL::Resources::Glossary`:

```rb
client.list_glossaries               # => Array of DeepL::Resources::Glossary
client.get_glossary(glossary)        # => DeepL::Resources::Glossary, without the entries
client.get_glossary_entries(glossary)
# => {"Hello World"=>"Hola Tierra", "car"=>"auto"}
client.delete_glossary(glossary)     # => nil
```

`get_glossary_languages` returns the language pairs supported by glossaries, as
`DeepL::Resources::LanguagePair` objects with `source_lang` and `target_lang`. A missing
glossary raises `DeepL::Exceptions::NotFound`. Glossaries with several language pairs are
managed with the methods in [Multilingual glossaries](#multilingual-glossaries), which also
handle v2 glossaries.

In text translation, glossaries are passed in `glossary_ids` of the `customizations` option
(see [Customizations](#customizations)), as glossary IDs or `Glossary` / `MultilingualGlossary`
objects:

```rb
customizations = DeepL::TranslationCustomizations.new(glossary_ids: [glossary])
translation = client.translate_text "I wish we had a car.", 'EN', 'ES',
                                    customizations: customizations

puts translation.text
# => Ojalá tuviéramos un auto.
```

Document translation takes the `glossary` option, a glossary ID or a `Glossary` /
`MultilingualGlossary` object, sent as `glossary_id`. The text translation options `glossary`
and `glossary_ids` are deprecated in favour of `customizations`:

```rb
handle = client.translate_document_upload 'my_document.docx', 'EN', 'ES',
                                          glossary: 'aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e'
```

To use more than one glossary at once in document translation, specify the `glossary_ids`
option with an array of up to 5 glossary IDs (as strings, `DeepL::Resources::Glossary` or
`DeepL::Resources::MultilingualGlossary` objects) instead of `glossary`. `glossary_ids` cannot
be combined with `glossary`, and raises `ArgumentError` if this rule is violated, more than 5
IDs are provided, or an entry is an empty ID or a glossary without its ID. For text
translation, glossaries can be used without `source_lang`: the API detects the source language
and uses the glossary's dictionary for the detected language pair. Document translation with
`glossary` or `glossary_ids` requires `source_lang` and raises `ArgumentError` without it:

```rb
# Document translation with multiple glossaries
handle = client.translate_document_upload 'my_document.docx', 'EN', 'ES',
                                          glossary_ids: ['aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e',
                                                         'bb59d8g1-1e13-524f-9b17-e6ccg1db8b7f']
```

### Multilingual glossaries

Multilingual glossaries (v3) group several language-pair dictionaries under one
glossary and are managed through `DeepL::Client`. Every method that takes a
glossary accepts its ID or a `DeepL::Resources::MultilingualGlossary` object; the
ID is URL-encoded in the request path. A dictionary's `entries` is a hash of
source term to target term. An empty glossary ID (or a glossary object without
one), an empty name, an empty language of a dictionary to delete, no dictionaries
on create, or a dictionary without entries raises
`ArgumentError` before anything is sent.

To create a multilingual glossary, pass a name and one
`DeepL::Resources::MultilingualGlossaryDictionaryEntries` (or a hash with
`:source_lang`, `:target_lang` and `:entries`) per language pair. Entries are given
as a hash (`{ 'Hello' => 'Hallo' }`), as source/target pairs or as a TSV string (one
source/target pair per line, separated by a tab); a hash dictionary may also give
them as a CSV string with `entries_format: 'csv'`. Entries given as a hash or as pairs are
always sent as TSV, whatever `entries_format` says. Terms not given as CSV are checked like v2
glossary terms: each term is stripped of surrounding whitespace, and an empty term,
one with a control character, a pair or TSV line that is not exactly two terms, or a
source term that appears twice raises
`DeepL::Exceptions::ValidationError` (an `ArgumentError`) before anything is sent. Empty or
whitespace-only CSV content raises `ArgumentError` before anything is sent; other CSV content is
sent as given. Further options, such as
`extra_body_parameters`, are given as additional keywords:

```rb
glossary = client.create_multilingual_glossary(
  'My Glossary',
  [
    DeepL::Resources::MultilingualGlossaryDictionaryEntries.new(
      'EN', 'DE', { 'Hello' => 'Hallo', 'World' => 'Welt' }
    ),
    { source_lang: 'EN', target_lang: 'FR', entries: [['Hello', 'Bonjour']] }
  ]
)

puts glossary.class
# => DeepL::Resources::MultilingualGlossary
puts glossary.id
# => 'aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e'
puts glossary.creation_time.class
# => Time
puts glossary.dictionaries.first.entry_count
# => 2
```

To create a multilingual glossary with one dictionary from CSV content (a string
or an IO), use `create_multilingual_glossary_from_csv`:

```rb
glossary = client.create_multilingual_glossary_from_csv(
  'My Glossary', 'EN', 'DE', File.read('entries.csv')
)
```

List or fetch multilingual glossaries with `list_multilingual_glossaries` and
`get_multilingual_glossary`. The glossary does not include the entries; fetch the
entries of one language pair with `get_multilingual_glossary_dictionary_entries`,
which raises `DeepL::Exceptions::NotFound` if the glossary has no dictionary for
that pair (the API answers 404; if it answers 200 with no entries instead, the
error's `http_status_code` is `nil`). The returned
object can be passed to the create, update and replace methods:

```rb
glossaries = client.list_multilingual_glossaries
glossary = client.get_multilingual_glossary 'aa48c7f0-0d02-413e-8a06-d5bbf0ca7a6e'

dictionary = client.get_multilingual_glossary_dictionary_entries(glossary, 'EN', 'DE')
puts dictionary.entries.inspect
# => {"Hello"=>"Hallo", "World"=>"Welt"}
```

`update_multilingual_glossary` renames the glossary and/or merges entries into
its dictionaries (a new language pair adds a dictionary). Keywords left `nil` are
not sent. `update_multilingual_glossary_name`,
`update_multilingual_glossary_dictionary` and
`update_multilingual_glossary_dictionary_from_csv` do one of these at a time. To
replace the entries of a dictionary instead, use
`replace_multilingual_glossary_dictionary` (or
`replace_multilingual_glossary_dictionary_from_csv`):

```rb
client.update_multilingual_glossary(
  glossary, name: 'Renamed Glossary',
            dictionaries: [{ source_lang: 'EN', target_lang: 'FR', entries: [['World', 'Monde']] }]
)
client.update_multilingual_glossary_name(glossary, 'Renamed Glossary')
client.update_multilingual_glossary_dictionary(
  glossary, { source_lang: 'EN', target_lang: 'FR', entries: [['World', 'Monde']] }
)
client.replace_multilingual_glossary_dictionary(
  glossary, { source_lang: 'EN', target_lang: 'DE', entries: [['Hello', 'Hallo'], ['car', 'Auto']] }
)
```

To delete one dictionary or the entire glossary (both return `nil`):

```rb
client.delete_multilingual_glossary_dictionary(glossary, 'EN', 'FR')
client.delete_multilingual_glossary(glossary)
```

### Spoken terms

Spoken terms collections improve the transcription of terms such as product
names. A collection holds one list of terms per language and is managed through
`DeepL::Client`. Every method that takes a collection accepts its ID or a
`DeepL::Resources::SpokenTerms` object; an empty ID, or an object without one,
raises `ArgumentError` before anything is sent. A `nil` or empty language does too.
Terms are passed and returned as arrays of strings.

To create a collection, pass a name and one `DeepL::Resources::SpokenTermsEntries`
(or a hash with `:lang` and `:entries`) per language. Terms are checked like
glossary terms: each term is stripped of surrounding whitespace and sent stripped,
and `create_spoken_terms`, `update_spoken_terms` and `replace_spoken_terms_list`
raise `DeepL::Exceptions::ValidationError` (an `ArgumentError`) before sending anything if a term is then empty or contains
a C0 or C1 control character (such as a tab or newline), U+2028 or U+2029.
Further options, such as `extra_body_parameters`, are given as additional
keywords:

```rb
spoken_terms = client.create_spoken_terms(
  'Product names',
  [DeepL::Resources::SpokenTermsEntries.new('en', ['DeepL', 'webhook'])]
)

puts spoken_terms.class
# => DeepL::Resources::SpokenTerms
puts spoken_terms.spoken_terms_id
# => 'a74d88fb-ed2a-4943-a664-a4512398b994'
puts spoken_terms.creation_time.class
# => Time
puts spoken_terms.term_lists.first.entry_count
# => 2
```

`creation_time` is `nil` if the API returns a malformed timestamp. List all
collections or fetch one with `list_spoken_terms` and `get_spoken_terms`:

```rb
collections = client.list_spoken_terms
spoken_terms = client.get_spoken_terms 'a74d88fb-ed2a-4943-a664-a4512398b994'
```

`update_spoken_terms` renames a collection and/or merges terms into the list of
each given language. Arguments that are not given are not sent:

```rb
client.update_spoken_terms(spoken_terms, name: 'Renamed')
client.update_spoken_terms(spoken_terms, name: 'Renamed',
                                         extra_body_parameters: { example_param: 'value' })
updated = client.update_spoken_terms(
  spoken_terms, term_lists: [{ lang: 'en', entries: ['authentication'] }]
)
puts updated.term_lists.first.entry_count
# => 3
```

To read the terms of one language, use `get_spoken_terms_entries`:

```rb
entries = client.get_spoken_terms_entries(spoken_terms, 'en')
puts entries.entries.inspect
# => ["DeepL", "authentication", "webhook"]
```

`replace_spoken_terms_list` replaces the terms of one language, or adds the list
if the language is new. It takes one `DeepL::Resources::SpokenTermsEntries` or a
hash with `:lang` and `:entries`:

```rb
term_list = client.replace_spoken_terms_list(
  spoken_terms, DeepL::Resources::SpokenTermsEntries.new('en', ['API'])
)
puts term_list.class
# => DeepL::Resources::SpokenTermsList
puts term_list.entry_count
# => 1
```

To delete the list of one language or the entire collection (both return `nil`):

```rb
client.delete_spoken_terms_list(spoken_terms, 'en')
client.delete_spoken_terms(spoken_terms)
```

### Style Rules

Style rules allow you to customize your translations using a managed, shared list
of rules for style, formatting, and more. Multiple style rule lists can be stored
with your account, each with a user-specified name and a uniquely-assigned ID
(`style_id`). `DeepL::Client` manages them with `get_all_style_rules`,
`create_style_rule`, `get_style_rule`, `update_style_rule_name`,
`update_style_rule_configured_rules` and `delete_style_rule`. Every method that
takes a style rule list accepts its ID string or a `DeepL::Resources::StyleRule`
object, and every method that takes a custom instruction its ID or a
`DeepL::Resources::CustomInstruction`. An empty ID (or an object without one), and
an empty name, language, label or prompt, raise `ArgumentError` before anything is
sent; so does an empty `source_language` of a custom instruction (`nil` leaves it unset).

#### Creating a style rule

Use `create_style_rule` with a name and language code. The optional keywords
`configured_rules` (category -> rule -> value) and `custom_instructions` (hashes
with `label`, `prompt` and optionally `source_language`) are sent as given;
keywords left `nil` are not sent. `extra_body_parameters` adds fields to the
request body.

```rb
client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'))

# Simple creation with just a name and language
style_rule = client.create_style_rule('My Style Rule', 'en')
puts "Created: #{style_rule.name} (#{style_rule.style_id})"

# Creation with configured rules and custom instructions
style_rule = client.create_style_rule(
  'Formal English',
  'en',
  configured_rules: { dates_and_times: { calendar_era: 'use_bc_and_ad' } },
  custom_instructions: [{ label: 'Tone', prompt: 'Always use formal language' }]
)
```

#### Retrieving and listing style rules

Use `get_style_rule` to retrieve a single style rule list, or `get_all_style_rules`
to list them one page at a time. `get_all_style_rules` returns a list of
`StyleRule` objects and accepts the optional keywords `page` (page number,
0-indexed), `page_size` (number of items per page) and `detailed`. When `true`,
the response includes `configured_rules` and `custom_instructions` for each style
rule list; when `false` (default), these fields are omitted for faster responses.
Keywords left `nil` are not sent.

```rb
# Get a single style rule list by ID
style_rule = client.get_style_rule('YOUR_STYLE_ID')
puts "#{style_rule.name} (#{style_rule.language})"

# List the first page of style rule lists
client.get_all_style_rules.each do |rule|
  puts "#{rule.name} (#{rule.style_id})"
end

# List with pagination
style_rules = client.get_all_style_rules(page: 0, page_size: 10)

# List with detailed configuration
client.get_all_style_rules(detailed: true).each do |rule|
  if rule.configured_rules
    puts "  Number formatting: #{rule.configured_rules.fetch('numbers', {}).keys.join(', ')}"
  end
end
```

#### Updating a style rule

Use `update_style_rule_name` to rename a style rule list, and
`update_style_rule_configured_rules` to replace its configured rules. Both accept
`extra_body_parameters`.

```rb
# Update the name
updated = client.update_style_rule_name(style_rule, 'New Name')

# Update configured rules
updated = client.update_style_rule_configured_rules(
  style_rule,
  { dates_and_times: { calendar_era: 'use_bc_and_ad' } }
)
```

`StyleRule#configured_rules` returns the configured rules as the API sends them: a
hash of category -> rule -> value with string keys, or `nil` when the response omits
them. Category and rule names are not validated; the API reference lists the
supported ones.

#### Managing custom instructions

Custom instructions allow you to add free-text prompts to a style rule list. Each
instruction has an `id`, `label`, `prompt`, and `source_language`. Use
`create_style_rule_custom_instruction`, `get_style_rule_custom_instruction`,
`update_style_rule_custom_instruction`, and `delete_style_rule_custom_instruction`
to manage them. An instruction is given as its ID or a
`DeepL::Resources::CustomInstruction` object; `source_language` is optional and
not sent if `nil`.

```rb
# Create a custom instruction
instruction = client.create_style_rule_custom_instruction(
  style_rule, 'Formal tone', 'Always use formal language'
)
puts "Created instruction: #{instruction.id}"

# Create with an optional source language
instruction = client.create_style_rule_custom_instruction(
  style_rule, 'Formal tone', 'Always use formal language', source_language: 'en'
)

# Get a custom instruction
instruction = client.get_style_rule_custom_instruction(style_rule, instruction)

# Update a custom instruction
updated = client.update_style_rule_custom_instruction(
  style_rule, instruction, 'Updated label', 'Use very formal language'
)

# Delete a custom instruction (returns nil)
client.delete_style_rule_custom_instruction(style_rule, instruction)
```

#### Deleting a style rule

Use `delete_style_rule` to delete a style rule list. It returns `nil`.

```rb
client.delete_style_rule('YOUR_STYLE_ID')
```

#### Using style rules in translations

Style rules can be used in `translate_text` by setting `style_rule` in the `customizations`
option (see [Customizations](#customizations)) to either a style rule ID string or a
`StyleRule` object. The text translation option `style_rule` is deprecated in favour of it:

```rb
# Using a style rule ID
customizations = DeepL::TranslationCustomizations.new(
  style_rule: 'dca2e053-8ae5-45e6-a0d2-881156e7f4e4'
)
translation = client.translate_text('Hello World', 'EN', 'ES', customizations: customizations)

# Or using a StyleRule object
style_rule = client.get_all_style_rules.first
translation = client.translate_text(
  'Hello World', 'EN', 'ES',
  customizations: DeepL::TranslationCustomizations.new(style_rule: style_rule)
)
```

A `style_rule` option can be passed to document translation
(`translate_document` or `translate_document_upload`), accepting either a style
rule ID string or a `StyleRule` object:

```rb
client.translate_document('my_document.docx', 'my_document_es.docx', 'EN', 'ES',
                          style_rule: 'dca2e053-8ae5-45e6-a0d2-881156e7f4e4')
```

### Style profiles

A style profile bundles glossaries, style rule lists and translation memories under one
name. `DeepL::Client` manages them with `create_style_profile`, `get_style_profile`,
`list_style_profiles`, `update_style_profile` and `delete_style_profile`. The last three
take a style profile ID string or a `DeepL::Resources::StyleProfile` object; the ID of a
profile is `style_profile_id`.

#### Creating a style profile

Only the name is required. The optional keywords are `description`, `industry`,
`glossary_ids`, `style_rule_ids`, `translation_memory_ids` and
`glossary_priority_order_enabled` (when `true`, the order of `glossary_ids` sets priority).
The component lists take IDs or the resource objects (`Glossary`, `MultilingualGlossary`,
`StyleRule`, `TranslationMemory`), which are sent as their IDs. If any component cannot be
used, the request fails and no style profile is created. `extra_body_parameters` adds
fields to the request body.

```rb
client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'))

# Only a name
profile = client.create_style_profile('Legal, German')

# With components
profile = client.create_style_profile(
  'Legal, German',
  description: 'Contract wording for the German market.',
  industry: 'Legal',
  glossary_ids: ['YOUR_GLOSSARY_ID'],
  style_rule_ids: [style_rule],        # a DeepL::Resources::StyleRule
  translation_memory_ids: ['YOUR_TM_ID'],
  glossary_priority_order_enabled: true
)
profile.class
# => DeepL::Resources::StyleProfile
profile.style_profile_id
# => "3f1c9d0e-7a24-4b58-9c31-8f0e5d2a1b47"
profile.style_rule_ids
# => ["YOUR_STYLE_ID"]
profile.creation_time.class
# => Time
```

`description` and `industry` are `nil` when the style profile has none.

#### Retrieving and listing style profiles

`list_style_profiles` returns an array of style profiles, one page at a time. It accepts
`page:` (0-indexed, default 0) and `page_size:` (default 10; values above 100 are reduced to
100).

```rb
profile = client.get_style_profile('YOUR_STYLE_PROFILE_ID')

profiles = client.list_style_profiles
profiles = client.list_style_profiles(page: 1, page_size: 100)
```

#### Updating a style profile

`update_style_profile` takes the same keywords as `create_style_profile`, plus `name`.
Keywords you leave out (or set to `nil`) are not sent and leave the field unchanged. An
empty string clears `description` or `industry`. A component list you send replaces the
linked list in full; an empty array unlinks all components of that kind.

```rb
updated = client.update_style_profile(
  'YOUR_STYLE_PROFILE_ID',
  name: 'Legal, German (2026)',
  industry: 'Legal',
  description: '',    # clears the description
  style_rule_ids: []  # unlinks all style rule lists
)
updated.description
# => nil
```

#### Deleting a style profile

`delete_style_profile` returns `nil`.

```rb
client.delete_style_profile('YOUR_STYLE_PROFILE_ID')
```

#### Using style profiles in translations

Pass the `style_profile` option, a style profile ID string or a `StyleProfile` object, to
`translate_text`, `translate_document` or `translate_document_upload` to apply the
profile's glossaries, style rule lists and translation memories. A component that does not
fit the language pair is left out. The option cannot be combined with `glossary`,
`glossary_ids`, `style_rule`, `translation_memory`,
`translation_memory_threshold` or `custom_instructions`, and for documents also not with
`translation_memory_ids`; the API rejects such requests.

```rb
translation = client.translate_text('The artist is here.', nil, 'DE', style_profile: profile)
puts translation.text
# => Der Maler ist hier.

client.translate_document('/path/to/document.docx', '/path/to/translated.docx', 'EN', 'DE',
                          style_profile: 'YOUR_STYLE_PROFILE_ID')
```

With documents, an unknown style profile is not rejected at upload: the translation fails
with a `DeepL::Exceptions::DocumentTranslationError` whose message contains
`Style profile not found.`

### Translation Memories

Translation memories allow you to store and reuse previously created translations.
They can be used in text translation requests to improve consistency by matching
against stored segments. Multiple translation memories can be stored with your
account, each with a source language and one or more target languages.

Translation memories can also be managed in the DeepL UI via
https://www.deepl.com/translation-memory.

`DeepL::Client` manages them with `list_translation_memories`,
`get_translation_memory`, `list_translation_memory_segments`,
`import_translation_memory_from_filepath`, `export_translation_memory_to_filepath`
and `delete_translation_memory`, plus the single steps of an import or export
described below. Every method that takes a translation memory accepts either a
string containing the translation memory ID or a `TranslationMemory` object, and
every method that takes a job accepts its ID or a `TranslationMemoryJob`. An empty
ID or upload URL, or an object without one, raises `ArgumentError` before any
request is sent; an export job without a download URL raises
`DeepL::Exceptions::Error`.

#### Listing translation memories

`list_translation_memories` returns a list of `TranslationMemory` objects for
your stored translation memories, one page at a time. It accepts the optional
keywords `page` (page number for pagination, 0-indexed) and `page_size` (number
of items per page, max 25). Keywords left `nil` are not sent.

```rb
client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'))

# List translation memories
client.list_translation_memories.each do |tm|
  puts "#{tm.name} (#{tm.translation_memory_id})"
  puts "  Source: #{tm.source_language}, Targets: #{tm.target_languages.join(', ')}"
  puts "  Segments: #{tm.segment_count}"
end

# List with pagination
translation_memories = client.list_translation_memories(page: 0, page_size: 10)
```

#### Retrieving a single translation memory

`get_translation_memory` retrieves one translation memory. In addition to the
fields returned by `list_translation_memories`, the resource carries the
`creation_time` and `updated_time` timestamps (`nil` if the API sends none or a
malformed one).

```rb
tm = client.get_translation_memory('YOUR_TM_ID')

puts tm.class
# => DeepL::Resources::TranslationMemory
puts tm.name
# => 'Legal'
puts tm.segment_count
# => 12
puts tm.creation_time.class
# => Time
```

#### Listing the segments of a translation memory

`list_translation_memory_segments` returns one page of the segments of a
translation memory as a `TranslationMemorySegments` object. Each segment holds
the source text and one target per target language of the translation memory.

Pagination is cursor-based: omit `page_cursor` on the first call, then pass the
`next_page_cursor` of the previous response until `next_page?` is `false`. The
method also accepts `page_size` (1-100, defaults to 50), `filter_text` (a
substring matched against the source and target texts, at least 2 characters)
and `filter_case_sensitive` (defaults to `false`). Keywords left `nil` are not
sent.

Note that `segment_count` is the number of segments stored in the translation
memory; a text filter does not reduce it.

```rb
page = client.list_translation_memory_segments('YOUR_TM_ID', page_size: 50)

puts page.class
# => DeepL::Resources::TranslationMemorySegments
puts page.segment_count
# => 12
puts page.segments.first.source_text
# => 'Quelltext Nummer 0'
puts page.segments.first.targets.first.target_text
# => 'Source text number 0'

# Walk through every page of segments
while page.next_page?
  page = client.list_translation_memory_segments('YOUR_TM_ID',
                                                 page_size: 50,
                                                 page_cursor: page.next_page_cursor)
end

# Only the segments matching a text
page = client.list_translation_memory_segments('YOUR_TM_ID',
                                               filter_text: 'Nummer 1',
                                               filter_case_sensitive: true)
```

#### Importing a translation memory

`import_translation_memory_from_filepath` creates a new translation memory from
a TMX file. It creates the import job, uploads the file and waits until the job
is completed, and returns the `TranslationMemoryJob`. Its result carries the ID
of the newly created translation memory. The optional keywords are
`display_name` (the name of the translation memory, defaults to the file name),
`content_type` (the MIME type of the file, declared in the job and sent with the
upload, defaults to `application/xml`), `timeout_s` and `extra_body_parameters`
(fields added to the body of the import job request). It raises an
`ArgumentError` before any request if the file does not exist. Every other
failure raises a `DeepL::Exceptions::TranslationMemoryJobError` with the original
error as `cause`: an empty or unreadable file (before any request), a failed job
creation or upload, a job that fails or expires (with the API's error message),
and an expired `timeout_s`. Its `job_id` is set as soon as the job was created,
so you can still query it, and its `job` is the last job status fetched (`nil`
before the first status check).

```rb
job = client.import_translation_memory_from_filepath('legal.tmx',
                                                     display_name: 'Legal',
                                                     timeout_s: 300)

puts job.class
# => DeepL::Resources::TranslationMemoryJob
puts job.status
# => 'completed'
puts job.result.translation_memory_id
# => 'a74d88fb-ed2a-4943-a664-a4512398b994'
puts job.result.skipped_segment_count
# => 0
```

The three steps can also be performed separately with
`create_translation_memory_import`, `upload_translation_memory_file` and
`wait_until_translation_memory_job_done`, for example to upload a file that is
not available on the local file system. `create_translation_memory_import`
accepts `content_type`, `display_name` and `extra_body_parameters`; keywords left
`nil` are not sent. An empty file name or a `content_length` that is not
positive raises `ArgumentError` before any request. The upload URL is a pre-signed storage URL outside of the
DeepL API, so no authorization header and, of the configured `headers`, only a
`User-Agent` is sent with the upload; the proxy, SSL and timeout settings of the client apply. A non-2xx
reply of a storage URL (for example 403 for an expired URL) raises a plain
`DeepL::Exceptions::Error` carrying `http_status_code`; its `should_retry?` is
`true` for 429 and 5xx.

```rb
content = File.binread('legal.tmx')
created = client.create_translation_memory_import('legal.tmx', content.bytesize,
                                                  content_type: 'application/xml',
                                                  display_name: 'Legal')

puts created.upload_url
# => 'https://...'

client.upload_translation_memory_file(created, content, content_type: 'application/xml')
job = client.wait_until_translation_memory_job_done(created.job_id)
```

Until the file is uploaded the job stays in the `awaiting_input` status and
`result.required_action` describes what is missing. The API detects the upload
asynchronously, so the job keeps reporting `awaiting_input` for a while
afterwards, typically around half a minute, before it completes.
`wait_until_translation_memory_job_done` therefore polls through that status
like any other non-terminal one. A job whose file is never uploaded does not
finish on its own, and a status the library does not know keeps it polling too, so pass
`timeout_s` to bound the wait.

#### Exporting a translation memory

`export_translation_memory_to_filepath` writes a translation memory to a TMX
file. It creates the export job, waits until it is completed and downloads the
result. It accepts `timeout_s` and wraps every failure in a
`DeepL::Exceptions::TranslationMemoryJobError` with the original error as
`cause`: an output file that already exists or a directory that does not exist or
is not writable (checked before the job is created, `job_id` and `job` are `nil`),
a job that fails or expires, an expired `timeout_s`, and a failed download or
write. Its `job_id` is set once the job was created, and `job` is the last job
status fetched.

```rb
job = client.export_translation_memory_to_filepath('YOUR_TM_ID', 'export.tmx')

puts job.status
# => 'completed'
```

The steps can be performed separately as well, with
`create_translation_memory_export`, `wait_until_translation_memory_job_done` and
`download_translation_memory_export`. Repeating the export of an unchanged
translation memory reuses the previously completed job instead of starting a new
one, which `reused_existing?` reports. Just like the upload URL, the download URL
is a pre-signed storage URL and is requested without an authorization header.
`download_translation_memory_export` raises a `SystemCallError` before the
download if the output file exists (`Errno::EEXIST`) or its directory is missing
or not writable (`Errno::ENOENT`, `Errno::EACCES`), and the `Errno` error of
writing the file.

```rb
created = client.create_translation_memory_export('YOUR_TM_ID')

puts created.reused_existing?
# => false

job = client.wait_until_translation_memory_job_done(created.job_id)

puts job.result.download_url
# => 'https://...'

client.download_translation_memory_export(job, 'export.tmx')
```

#### Tracking import and export jobs

`get_translation_memory_job` returns the current status of an import or export
job, and `wait_until_translation_memory_job_done` polls it every five seconds
until it is completed, raising a `DeepL::Exceptions::Error` with the API's error
message if the job failed or expired. A status the library does not know keeps it
polling. Pass `timeout_s` to give up after a number of seconds instead of
waiting forever; the last wait is cut so that the call never waits longer than
`timeout_s`.

`done?` is `true` once the job is completed, `ok?` is `false` once it failed or
expired (and `true` while it runs), and `finished?` is `true` once it is
completed, failed or expired.

```rb
job = client.get_translation_memory_job('YOUR_JOB_ID')

puts job.operation
# => 'import'
puts job.status
# => 'processing'
puts [job.done?, job.ok?, job.finished?].inspect
# => [false, true, false]
```

The status is one of `awaiting_input`, `processing`, `completed`, `failed` or
`expired`.

#### Deleting a translation memory

`delete_translation_memory` deletes a translation memory. It returns `nil`.

```rb
client.delete_translation_memory('YOUR_TM_ID')
```

#### Using a translation memory in translations

To use translation memories in `translate_text`, set `translation_memories` in the
`customizations` option (see [Customizations](#customizations)) to
`DeepL::TranslationMemoryCustomization` entries. Each takes a translation memory ID string or a
`TranslationMemory` object and an optional `threshold:`, the minimum matching percentage for
fuzzy matches (the API defaults to 75). The text translation options `translation_memory` and
`translation_memory_threshold` are deprecated in favour of it.

```rb
# Using a translation memory ID
memory = DeepL::TranslationMemoryCustomization.new('YOUR_TM_ID', threshold: 80)
translation = client.translate_text(
  'Hello, world!', 'EN', 'DE',
  customizations: DeepL::TranslationCustomizations.new(translation_memories: [memory])
)

# Or using a TranslationMemory object
memory = DeepL::TranslationMemoryCustomization.new(client.list_translation_memories.first)
translation = client.translate_text(
  'Hello, world!', 'EN', 'DE',
  customizations: DeepL::TranslationCustomizations.new(translation_memories: [memory])
)
```

The `translation_memory`, `translation_memory_ids` and `translation_memory_threshold` options
can be passed to document translation via `translate_document_upload` (or
`translate_document`). The `translation_memory` option accepts either a
translation memory ID string or a `TranslationMemory` object. `translation_memory_ids` accepts
up to 5 of them, as an array of ID strings or `TranslationMemory` objects; each segment is
compared against all of them and the best match is applied, wherever it is stored, so the order
sets no priority. The API leaves out translation memories it cannot use, without an error.
`translation_memory_ids` cannot be combined with `translation_memory`, and an empty array is not
sent. `translation_memory_threshold` (0-100) applies to every translation memory and requires
`translation_memory` or a non-empty `translation_memory_ids`; without them, or with a value
outside 0 to 100, it raises `ArgumentError` before anything is sent:

```rb
handle = client.translate_document_upload('my_document.docx', 'EN', 'DE',
                                          translation_memory: 'YOUR_TM_ID',
                                          translation_memory_threshold: 80)
handle = client.translate_document_upload('my_document.docx', 'EN', 'DE',
                                          translation_memory_ids: ['YOUR_TM_ID', 'OTHER_TM_ID'],
                                          translation_memory_threshold: 80)
```

### Example documents

An example document is a document written in the language you translate into. Translations
that reference it adapt to its style, tone and terminology. Only fully imported documents are
example documents, their content cannot be retrieved, and they cannot be edited: import a new
one instead.

`DeepL::Client` manages them with `list_example_documents`, `get_example_document`,
`import_example_document_from_filepath` and `delete_example_document`, plus the single steps
of an import described below. Every method that takes an example document accepts either its
ID or a `DeepL::Resources::ExampleDocument`, and every method that takes a job accepts its ID
or a `DeepL::Resources::ExampleDocumentJob`. An empty ID or upload URL, or an object without
one, raises `ArgumentError` before any request is sent.

#### Listing and retrieving example documents

`list_example_documents` returns one page of `ExampleDocument` objects, newest first. It
accepts the optional keywords `page` (0-indexed) and `page_size`; keywords left `nil` are not
sent. `get_example_document` retrieves one example document.

```rb
client.list_example_documents(page: 0, page_size: 10).each do |document|
  puts "#{document.name} (#{document.example_document_id})"
  puts "  Language: #{document.source_language}, created: #{document.creation_time}"
end

document = client.get_example_document('YOUR_EXAMPLE_DOCUMENT_ID')
```

`source_language` is the language the document is written in, detected during the import; the
document applies to translations into this language.

#### Importing an example document

`import_example_document_from_filepath` creates a new example document from a file. It creates
the import job, uploads the file and waits until the job is completed, and returns the
`ExampleDocumentJob`; its `example_document_id` is the ID of the new example document. The
file name sent is the base name of the path, and its extension decides how the file is read
(for example `.txt`, `.docx`, `.pptx`, `.xlsx`, `.html`, `.md`, `.srt`, `.xliff` or `.pdf`).
The optional keywords are `display_name` (defaults to the file name), `content_type` (the
MIME type, declared in the job and sent with the upload; without it none is declared and the
upload is sent as `application/octet-stream`), `timeout_s` and `extra_body_parameters`.

It raises an `ArgumentError` before any request if the file does not exist. Every other failure
raises a `DeepL::Exceptions::ExampleDocumentJobError` with the original error as `cause`: an
empty or unreadable file (before any request), a failed job creation or upload, a job that
fails or expires (with the API's error message), and an expired `timeout_s`. Its `job_id` is
set as soon as the job was created, and its `job` is the last job status fetched (`nil` before
the first status check).

```rb
job = client.import_example_document_from_filepath('newsletter.txt',
                                                   display_name: 'Member newsletter',
                                                   timeout_s: 300)

puts job.status
# => 'completed'
puts job.example_document_id
# => '32f1815a-be0b-4ed8-9e73-d375f0131295'
puts job.result.skipped_chunk_count
# => 0
```

`skipped_chunk_count` is the number of passages of the document that were not stored; a
non-zero value does not mean the import failed.

The three steps can also be performed separately with `create_example_document_import`,
`upload_example_document_file` and `wait_until_example_document_job_done`.
`create_example_document_import` accepts `content_type`, `display_name` and
`extra_body_parameters`; keywords left `nil` are not sent. An empty file name or a
`content_length` that is not positive raises `ArgumentError` before any request. As for
translation memories, the upload URL is a pre-signed storage URL: the upload is sent without an
authorization header, and a non-2xx reply raises a plain `DeepL::Exceptions::Error` carrying
`http_status_code`.

```rb
content = File.binread('newsletter.txt')
created = client.create_example_document_import('newsletter.txt', content.bytesize,
                                                display_name: 'Member newsletter')
client.upload_example_document_file(created, content)
job = client.wait_until_example_document_job_done(created.job_id, timeout_s: 300)
```

`get_example_document_job` returns the current status of an import job once, and
`wait_until_example_document_job_done` polls it every five seconds until it is completed,
raising a `DeepL::Exceptions::Error` with the API's error message if the job failed or expired.
As for translation memory jobs, the job reports `awaiting_input` for a while after the upload,
`done?` is `true` once the job is completed, `ok?` is `false` once it failed or expired, and a
status the library does not know is kept as a string.

#### Deleting an example document

`delete_example_document` deletes an example document and returns `nil`. Deleting an example
document that was already deleted succeeds.

```rb
client.delete_example_document('YOUR_EXAMPLE_DOCUMENT_ID')
```

#### Using an example document in translations

Set `example_document_ids` in the `customizations` option of `translate_text` (see
[Customizations](#customizations)) to example document IDs or `ExampleDocument` objects:

```rb
document = client.get_example_document('YOUR_EXAMPLE_DOCUMENT_ID')
translation = client.translate_text(
  'Hello, world!', 'EN', 'DE',
  customizations: DeepL::TranslationCustomizations.new(example_document_ids: [document])
)
```

### Monitor usage

To check current API usage, call `get_usage`. It returns a `DeepL::Resources::Usage`. Each
usage type is a `DeepL::Resources::Usage::Detail` with `count`, `limit` and `limit_reached?`.
`any_character_limit_reached?` is `true` if the account's character limit (`character`) or this
API key's character limit (`api_key_character`, API Pro) is reached; the speech minutes have
their own details:

```rb
usage = client.get_usage

puts usage.character.count
# => 180118
puts usage.character.limit
# => 1250000
puts 'Character limit reached.' if usage.any_character_limit_reached?
```

For API Pro users, the response also contains this API key's usage, speech usage, the billing
period and a per-product breakdown. These fields are `nil` when the response does not contain
them (e.g. for API Free users). `any_character_limit_reached?` considers `api_key_character`
but not the speech usage; call `limit_reached?` on it directly, e.g.
`usage.speech_to_text_minutes.limit_reached?`:

```rb
usage = client.get_usage

# Characters used by the whole account vs. by this API key
puts "account: #{usage.character}"
# => account: 5947223 of 1000000000000
puts "this key: #{usage.api_key_character}"
# => this key: 636 of 1000000000000

puts usage.speech_to_text_minutes   # => 30 of 600
puts usage.speech_to_speech_minutes # => 12 of 600
puts usage.start_time               # => 2025-05-13 09:18:42 UTC (Time)
puts usage.end_time                 # => 2025-06-13 09:18:42 UTC (Time)

usage.products&.each do |product|
  # product_type and billing_unit are plain strings, e.g. 'translate' and 'characters'
  puts "#{product.product_type}: key #{product.api_key_unit_count}, " \
       "account #{product.account_unit_count} #{product.billing_unit}"
end
# => translate: key 636, account 5941580 characters
```

### Translate documents

To translate a document, use the `translate_document` method of `DeepL::Client`. It uploads
the document, waits until the translation is done and writes the translated document to the
output path, which must not exist yet. It returns the final
`DeepL::Resources::DocumentTranslationStatus`:

```rb
status = client.translate_document('/path/to/spanish_document.pdf',
                                   '/path/to/translated_document.pdf', 'ES', 'EN')
puts status.billed_characters
# => 2045
```

A missing input file raises `ArgumentError` before anything is sent. Every other failure raises
`DeepL::Exceptions::DocumentTranslationError`: an existing output file (which is kept) or one
whose directory is missing or not writable, and an invalid argument of the upload such as an
unknown option, all detected before anything is sent (`document_handle` is `nil`), as well as a
failed upload or translation. Once the upload succeeded, its `document_handle`
is set, so you can still query the status and download the document. If a DeepL error caused
it, its `http_status_code` and `should_retry?` are copied from that error. `timeout_s:` limits the wait after the upload in seconds; by default
`translate_document` waits until the translation is done or failed:

```rb
begin
  client.translate_document('/path/to/document.docx', '/path/to/translated.docx', 'EN', 'DE',
                            timeout_s: 600, formality: 'more')
rescue DeepL::Exceptions::DocumentTranslationError => e
  puts "Translation failed: #{e.message}, document: #{e.document_handle&.document_id}"
end
```

The steps are also exposed. `translate_document_upload` returns a
`DeepL::Resources::DocumentHandle` (`document_id`, `document_key`). To resume from a stored ID
and key, create the handle with `DeepL::Resources::DocumentHandle.new(document_id, document_key)`.
`translate_document_wait_until_done(handle, timeout_s: nil)` queries the status every 5 seconds
until the translation is done and returns that status; it raises `DeepL::Exceptions::Error`
with the API's error message if the translation fails, and when `timeout_s` expires. A status
the library does not know keeps it polling, so pass `timeout_s` to bound the wait.
`translate_document_get_status` queries the status once, and `translate_document_download`
writes the translated document to a path that must not exist yet. Before the request it raises
a `SystemCallError` if the output file exists (`Errno::EEXIST`) or its directory is missing or
not writable (`Errno::ENOENT`, `Errno::EACCES`); it raises
`DeepL::Exceptions::DocumentNotReadyError` if the translation is not done yet.

```rb
handle = client.translate_document_upload('/path/to/spanish_document.pdf', 'ES', 'EN',
                                          filename: 'report.pdf')
status = client.translate_document_get_status(handle)
puts "#{status.status}, ok: #{status.ok?}, done: #{status.done?}"
# => translating, ok: true, done: false
client.translate_document_wait_until_done(handle)
client.translate_document_download(handle, '/path/to/translated_document.pdf')
```

A `DeepL::Resources::DocumentTranslationStatus` has `document_id`, `status` (a string;
`DeepL::Constants::DocumentStatusCode` has the values `QUEUED`, `TRANSLATING`, `DONE` and
`ERROR`), `seconds_remaining`, `billed_characters` and `error_message`, and the predicates
`done?` (done), `error?` (failed), `ok?` (not failed, also while queued or translating)
and `finished?` (done or failed).

You can also pass additional options to document translation methods, including `extra_body_parameters`:

```rb
doc_handle = client.translate_document_upload('/path/to/spanish_document.pdf', 'ES', 'DE',
                                              formality: 'more',
                                              extra_body_parameters: { example_param: 'true' })
```

Document translation options include:

- `filename`: the file name sent with the upload, including its
  extension. Defaults to the base name of the input path.
- `formality`: same as for text translation.
- `glossary` / `glossary_ids`: see the glossary sections above.
- `output_format`: file extension of the desired output format, e.g. `'pdf'` to translate
  a `docx` into a PDF.
- `enable_watermark`: `true` adds a "Translated by DeepL" watermark to the translated
  document. The API supports it only for `docx` and `pdf` output and ignores it for other
  formats. When not set, the parameter is not sent.
- `style_rule`, `style_profile`, `translation_memory`: same as in text translation; see the
  style rules, style profiles and translation memory sections above.
- `translation_memory_ids`: up to 5 translation memories (ID strings or `TranslationMemory`
  objects), sent as one comma-separated field. Not together with `translation_memory`. See the
  translation memory section above.
- `translation_memory_threshold`: integer 0-100, applied to every translation memory; requires
  `translation_memory` or a non-empty `translation_memory_ids`, otherwise `ArgumentError`.
- `custom_instructions`: up to 10 instructions (strings) of at most 300 characters each, for
  example `['Use a friendly, diplomatic tone']`; a single string is sent as one instruction.
  Sent as one field holding a JSON array. Not together with `style_profile`.

The SDK does not check the limits of `translation_memory_ids` and `custom_instructions` or the
combinations above; the API rejects them with `DeepL::Exceptions::BadRequest`. An empty array is
not sent.

```rb
client.translate_document('/path/to/document.docx', '/path/to/translated.pdf', 'EN', 'DE',
                          output_format: 'pdf', enable_watermark: true)
```

The `extra_body_parameters` option allows you to pass arbitrary parameters in the request body. This can be used to access beta features by adding new parameters, or to override built-in parameters (such as `target_lang`, `source_lang`, etc.) for testing purposes. In a document upload, a `nil` value removes the field from the form, the library's own field of that name included.

### Admin API

The Admin API lets you manage the developer keys of your organization and retrieve usage analytics. It requires an admin API key, which you can create in the "Admin API Keys" tab of your DeepL account. Admin keys cannot be used for translation, and developer keys cannot access the Admin API: the API rejects a wrong key with `DeepL::Exceptions::AuthorizationFailed`.

Create a `DeepL::AdminClient` with your admin key. It reads no environment variables and uses the `https://api.deepl.com` server by default. The admin key is trimmed. It also accepts the `server_url:`, `headers:`, `max_retries:`, `timeout:`, `proxy:`, `send_platform_info:`, `app_info:`, `http_client_options:` and `logger:` keyword arguments of [`DeepL::Client`](#creating-a-client); without `server_url:` it uses `https://api.deepl.com`, also for keys ending in `:fx`.

```rb
admin_client = DeepL::AdminClient.new('YOUR_ADMIN_KEY')
```

#### Managing developer keys

```rb
key = admin_client.create_developer_key(label: 'Staging Team Key')
puts "Created #{key.label} (#{key.key_id})"

admin_client.list_developer_keys.each do |developer_key|
  puts "#{developer_key.label}: deactivated=#{developer_key.deactivated?}"
end

key = admin_client.rename_developer_key(key, 'Production Team Key')

# Changes only the given limits; the others keep their current value.
# nil removes a limit (unlimited) and 0 blocks that usage.
key = admin_client.set_developer_key_usage_limits(key, characters: 500_000,
                                                       speech_to_text_milliseconds: 60_000)
key = admin_client.set_developer_key_usage_limits(key, speech_to_speech_milliseconds: nil)

# Deactivation is permanent.
admin_client.deactivate_developer_key(key)
```

`rename_developer_key`, `set_developer_key_usage_limits` and `deactivate_developer_key` accept either a key ID or a `DeepL::Resources::DeveloperKey` object and return the updated `DeepL::Resources::DeveloperKey`. `set_developer_key_usage_limits` accepts `characters:`, `speech_to_text_milliseconds:` and `speech_to_speech_milliseconds:`; any other keyword raises `ArgumentError` before a request is sent (send fields the library does not model with `extra_body_parameters:`). `create_developer_key` takes the label as the `label:` keyword argument; without it the API labels the key "DeepL API Key". Label and limit values are sent as given and validated by the API. `create_developer_key`, `deactivate_developer_key`, `rename_developer_key` and `set_developer_key_usage_limits` also accept `extra_body_parameters:`, a hash added to the request body last that replaces fields of the same name. A response without a `key_id` raises `DeepL::Exceptions::Error`. `label` and `usage_limits` are `nil` when the response does not contain them.

A failed `create_developer_key` request is retried only after HTTP 429 or a transient network failure while connecting, such as a DNS resolution error, a refused connection, an unreachable host or network, a connection timeout or a reset during the TLS or proxy handshake, when the API cannot have created the key, like the other requests of the library that create a resource. Other requests are retried like all other requests of the library.

#### Retrieving usage analytics

`get_usage_analytics` returns a `DeepL::Resources::AdminUsageReport` for a date range. Dates are UTC calendar days, and both the start day and the end day are included. They can be `Date`, `Time` or `DateTime` objects or `YYYY-MM-DD` strings. For `Time` and `DateTime` values the SDK sends the UTC date of that moment, so `Time.new(2026, 10, 20, 0, 0, 0, '+02:00')` is sent as `2026-10-19`. An invalid date raises `ArgumentError` without sending a request. The API requires the end date to be after the start date, so a report covers at least two days, and at most 366 days after it; otherwise `get_usage_analytics` and `get_custom_tag_usage_analytics` raise `DeepL::Exceptions::BadRequest`. Use `group_by:` to break the usage down by key (`DeepL::Constants::AdminUsageGroupBy::KEY`, see `key_usages`) or by key and day (`DeepL::Constants::AdminUsageGroupBy::KEY_AND_DAY`, see `key_and_day_usages`). The `group_by` of the report is the raw string the API returns. The usage breakdowns include `speech_to_text_minutes` and `speech_to_speech_minutes`. `speech_to_speech_minutes` of a usage breakdown, and `total_usage`, `start_date` and `end_date` of a report, are `nil` when the response does not contain them.

```rb
report = admin_client.get_usage_analytics('2026-06-01', '2026-07-01',
                                          group_by: DeepL::Constants::AdminUsageGroupBy::KEY)
puts "Total characters: #{report.total_usage&.total_characters}"
report.key_usages.each do |key_usage|
  puts "#{key_usage.api_key_label}: #{key_usage.usage.total_characters}"
end
```

`get_custom_tag_usage_analytics` returns a `DeepL::Resources::CustomTagUsageReport` with the usage per custom tag, for a date range with the same limits. Use `aggregate_by:` to choose between the whole period (`DeepL::Constants::CustomTagUsageAggregateBy::PERIOD`, the default) and per-day usage (`DeepL::Constants::CustomTagUsageAggregateBy::DAY`). The results are paginated: pass the `next_page` value of a report as `page:` to get the next page. The `aggregate_by` of a custom tag report is the raw string the API returns. `speech_to_speech_minutes` of a custom tag breakdown is `nil` when the response does not contain it.

```rb
page = nil
loop do
  report = admin_client.get_custom_tag_usage_analytics('2026-06-01', '2026-07-01', page: page)
  report.usage.each do |tag_usage|
    puts "#{tag_usage.custom_tag}: #{tag_usage.breakdown.total_characters}"
  end
  break if report.next_page.nil?

  page = report.next_page
end
```

`get_language_pair_usage_analytics` returns a `DeepL::Resources::LanguagePairUsageReport` with the usage per source and target language pair, for a date range in the same date formats. The API rejects a `start_date` after the current UTC day or more than 63 days back with `DeepL::Exceptions::BadRequest`; the data runs up to the previous UTC day. Use `group_by:` (`DeepL::Constants::LanguagePairUsageGroupBy::KEY`) to split the usage by API key, which sets `api_key` and `api_key_label` of each entry (`-` and `unknown` for keys no longer on the account), and `aggregate_by:` (`DeepL::Constants::CustomTagUsageAggregateBy`) for per-day usage, which sets `usage_date`. `group_by`, `aggregate_by` and `page` are sent only when given, and as given. The results are paginated like the custom tag report: pass `next_page` as `page:`. `group_by` of the report is the list of strings the API returns, empty without `group_by:`. `language_pair_usages` is empty for accounts without language pair-level data. Each `usage` is a `DeepL::Resources::AdminUsageBreakdown`.

```rb
report = admin_client.get_language_pair_usage_analytics(
  '2026-10-01', '2026-10-14', group_by: DeepL::Constants::LanguagePairUsageGroupBy::KEY,
                              aggregate_by: DeepL::Constants::CustomTagUsageAggregateBy::DAY
)
report.language_pair_usages.each do |pair|
  puts "#{pair.usage_date} #{pair.api_key_label} #{pair.source_language}->#{pair.target_language}: " \
       "#{pair.usage.total_characters}"
end
```

### Sending additional HTTP headers

`DeepL::Client.new(key, headers: { 'X-DeepL-Reporting-Tag' => 'my-tag' })` sends the headers
with every DeepL API request of that client, for example the `X-DeepL-Reporting-Tag` header
for usage reporting (see the [cookbook entry](https://developers.deepl.com/docs/learning-how-tos/cookbook/sending-custom-reporting-tags-from-client-libraries)):

```rb
client = DeepL::Client.new(auth_key, headers: { 'X-DeepL-Reporting-Tag' => 'my-tag' })
translation = client.translate_text 'Hello, world!', 'EN', 'DE'
```

A header in `headers:` replaces a library
header of the same name, in any casing, `Authorization` and `User-Agent` included, except
`Content-Type`, `Content-Length`, `Transfer-Encoding` and `Host`, which the library always sets.
Pre-signed translation memory storage URLs get only the `User-Agent`, the caller's if one is
set.

### Handle exceptions

You can capture and process exceptions that may be raised during API calls. These are all the possible exceptions:

| Exception class | Description |
| --------------- | ----------- |
| `DeepL::Exceptions::AuthorizationFailed` | The authorization process has failed. Check your `auth_key` value. |
| `DeepL::Exceptions::BadRequest` | Something is wrong in your request. Check `exception.message` for more information. |
| `DeepL::Exceptions::ConnectionError` | No complete HTTP response from the API: a DNS, connection or timeout failure, or a response body cut off before its `Content-Length`, after all retries (`should_retry?` is true), or a TLS failure, a proxy failure (the proxy refuses `CONNECT`) or a malformed response, raised without retrying (`should_retry?` is false). Requests that create a resource retry fewer failures, see [Retries and timeouts](#retries-and-timeouts). The original exception is `exception.cause`. |
| `DeepL::Exceptions::DocumentNotReadyError` | A subclass of `ServerError`: HTTP 503 on a document download, the translated document is not ready yet. |
| `DeepL::Exceptions::DocumentTranslationError` | An error occured during document translation. Check `exception.message` for more information; `exception.document_handle` is the handle of the uploaded document, `nil` if the upload failed; `http_status_code` and `should_retry?` are those of the DeepL error that caused it, if any. |
| `DeepL::Exceptions::TranslationMemoryJobError` | Any failure of `import_translation_memory_from_filepath` or `export_translation_memory_to_filepath` except a missing input file. `exception.job_id` is the ID of the job once it was created, `nil` before; `exception.job` is the last `TranslationMemoryJob` status fetched, `nil` before the first status check; `exception.cause` is the original error, and `http_status_code` and `should_retry?` are those of a DeepL error cause. |
| `DeepL::Exceptions::LimitExceeded` | You've reached the API's call limit. |
| `DeepL::Exceptions::QuotaExceeded` | You've reached the API's character limit. |
| `DeepL::Exceptions::RequestError` | Any other HTTP error status. Its message contains the status and the API's message; check `exception.response` and `exception.request` for more information. |
| `DeepL::Exceptions::RequestEntityTooLarge` | Your request is too large, reduce the amount of data you are sending. The API has a request size limit of 128 KiB. |
| `DeepL::Exceptions::ServerError` | An error occured in the DeepL API (HTTP 5xx), raised after all retries. |

All of them are subclasses of `DeepL::Exceptions::Error`, which is also raised for a response
that cannot be parsed. An invalid argument raises `ArgumentError` before any request is sent;
for an invalid glossary or spoken terms term it is the subclass
`DeepL::Exceptions::ValidationError`. A method that writes a file raises a `SystemCallError`
(`Errno::*`) for an output path it cannot use, where its documentation says so. Errors of an
HTTP response carry the status as an `Integer` in
`exception.http_status_code` (`nil` otherwise), and their message ends with the API's error
message when the response has one, for example `Quota exceeded. The character limit has been
reached: <API message>`.

An exampling of handling a generic exception:

```rb
def my_method(client)
  item = client.translate_text 'This is my text', nil, 'ES'
rescue DeepL::Exceptions::RequestError => e
  puts 'Oops!'
  puts "Code: #{e.response.code}"
  puts "Response body: #{e.response.body}"
  puts "Request body: #{e.request.body}"
end
```

### Logging

To enable logging, pass a suitable logging object (e.g. the default `Logger` from the Ruby standard library) as the `logger:` of the client. The library logs HTTP requests to `INFO` and debug information to `DEBUG`. Example:

```rb
require 'logger'

logger = Logger.new(STDOUT)
logger.level = Logger::INFO

client = DeepL::Client.new(ENV.fetch('DEEPL_AUTH_KEY'), logger: logger)
```

### Retries and timeouts

Requests that fail with HTTP 429, any 5xx status or a transient network failure (DNS, refused
or reset connection, broken pipe, unreachable host, timeout, response body cut off before its
`Content-Length`) are retried up to `max_retries:`
times (default 5) with exponential backoff; a request is sent at most `max_retries:` + 1 times.
Each attempt has a timeout of `timeout:` seconds (default 10). After the last retry, network
failures raise `DeepL::Exceptions::ConnectionError`. TLS failures (including certificate
verification), proxy failures (the proxy refuses `CONNECT`, e.g. with 407) and malformed
responses are not retried and are raised the same way at once.
Requests that create a resource are only retried when the request was not sent (HTTP 429, or a
transient network failure while connecting, before any request byte is written: DNS failure, refused
connection, unreachable host or network, connection timeout, a reset during the TLS or proxy
handshake), so that a retry cannot create a second resource: `create_glossary`,
`create_glossary_from_csv`, `create_multilingual_glossary`, `create_multilingual_glossary_from_csv`,
`create_spoken_terms`, `create_style_rule`, `create_style_rule_custom_instruction`,
`create_style_profile`, the document upload of `translate_document` and `translate_document_upload`,
the translation memory import and export job creation, and `AdminClient#create_developer_key`. Their
other failures are raised at once: a 5xx reply as `DeepL::Exceptions::ServerError` and a network
failure as `DeepL::Exceptions::ConnectionError`, both with `should_retry?` false for a failure before
the response. A response cut off mid-body, after its headers arrived, is not retried either, but its
`DeepL::Exceptions::ConnectionError` has `should_retry?` true, whatever the network failure.

### Proxy configuration

Pass a proxy to the client as a URL string, a `URI`, or a hash with `proxy_addr` and
`proxy_port` (string or symbol keys, both required):

```rb
client = DeepL::Client.new(auth_key, proxy: 'http://user:password@localhost:3128')
client = DeepL::Client.new(auth_key, proxy: URI('http://localhost:3128'))
client = DeepL::Client.new(auth_key, proxy: { proxy_addr: 'localhost', proxy_port: 3128 })
```

The URL scheme must be `http` or `https`; any other scheme raises `ArgumentError`. With an
`https` proxy URL the connection to the proxy uses TLS. This needs net-http 0.5.0 or later
(bundled from Ruby 3.4; on older Rubies add `gem 'net-http', '>= 0.5'`) and an `https` server
URL; otherwise `ArgumentError` is raised. Net::HTTP does not verify the proxy's certificate. The
hash form is always a plain HTTP proxy.

Any other value, such as a hash with only one of the two keys or a blank `proxy_addr`, a URL with an
empty host (`http://`, `http://:8080`) or a URL with another scheme, raises `ArgumentError`. `DeepL::HTTPClientOptions` takes the proxy in the same forms, together with
certificate, SSL verification and timeout options, given as `http_client_options:`:

```rb
options = DeepL::HTTPClientOptions.new({ 'proxy_addr' => 'localhost', 'proxy_port' => 3128 })
client = DeepL::Client.new(auth_key, http_client_options: options)
```

### Anonymous platform information

By default, we send some basic information about the platform the client library is running on with each request, see [here for an explanation](https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers/User-Agent). This data is completely anonymous and only used to improve our product, not track any individual users. If you do not wish to send this data, create the client with `send_platform_info: false`.

You can also completely replace the `User-Agent` header with `headers: { 'User-Agent' => 'myCustomUserAgent' }`.

### Writing a plugin

If you use this library in an application, please identify the application by setting the name and version of the plugin:

```rb
client = DeepL::Client.new(auth_key, app_info: { app_name: 'MyTranslationPlugin',
                                                 app_version: '1.0.1' })
```

This information is passed along when the library makes calls to the DeepL API. Both name and version are required. Please note that a `User-Agent` in `headers:` overrides this setting; if you set one, identify your application in it yourself.

## Options Constants

The available values for various possible options are provided under the `DeepL::Constants` namespace. The currently available options are

`TagHandling`
`SplitSentences`
`ModelType`
`Formality`
`WritingStyle`
`Tone`

To view all the possible options for a given constant, call `options`:

```rb
all_available_tones = DeepL::Constants::Tone.options
```

To check if a given string is a possible option for a given constant, call `valid?`:

```rb
DeepL::Constants::Tone.valid?('friendly') # true
DeepL::Constants::Tone.valid?('rude') # false
```

## Integrations

### Ruby on Rails

You may create one client in an initializer on your `config/initializers` folder and use it
anywhere in your code (controllers, models, views, jobs, plain ruby objects…). For example:

```rb
# config/initializers/deepl.rb
DEEPL_CLIENT = DeepL::Client.new(Rails.application.credentials.deepl_auth_key)
```

### i18n-tasks

You may also take a look at [`i18n-tasks`](https://github.com/glebm/i18n-tasks), which is a gem
that helps you find and manage missing and unused translations. `deepl-rb` is used as one of the
backend services to translate content.

## Development

Clone the repository, and install its dependencies:

```sh
git clone https://github.com/DeepL/deepl-rb
cd deepl-rb
bundle install
```

There are two suites of specs, which must run in separate processes:

- `spec/offline` tests options, validation, errors, retries and polling against intercepted
  requests (WebMock). It needs no key and no network:

  ```
  bundle exec rspec spec/offline
  ```

- `spec/real_api` sends every endpoint once to the real API. Set `DEEPL_AUTH_KEY` to a test key,
  `DEEPL_ADMIN_KEY` to an admin key for the Admin API specs, and `DEEPL_SERVER_URL` if the keys
  are not for the default server. The specs create resources named `sdktest-ruby-...` and delete
  them again; developer keys cannot be deleted and are deactivated instead. The Admin API spec creates a key, renames it, sets its limits and deactivates it:

  ```
  DEEPL_AUTH_KEY=... DEEPL_ADMIN_KEY=... bundle exec rspec spec/real_api
  ```

To run the offline specs and rubocop, use

```
bundle exec rake test
```

## Acknowledgements

This library was originally developed by [Daniel Herzog](mailto:info@danielherzog.es), we are grateful for his contributions. Beginning with v3.0.0, DeepL took over development and officially supports and maintains the library together with Daniel.
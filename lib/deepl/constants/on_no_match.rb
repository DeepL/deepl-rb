# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Constants
    # Values of +DeepL::TranslationCustomizations#on_no_match+: what happens to a text when a
    # glossary has no dictionary for its language pair. Any other string is sent as given.
    class OnNoMatch < BaseConstant
      FAIL = 'fail'
      SKIP = 'skip'
    end
  end
end

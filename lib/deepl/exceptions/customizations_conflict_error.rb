# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Exceptions
    ##
    # Raised by +DeepL::Client#translate_text+ before any request when the +customizations+ option
    # is combined with a flat customization option or +style_profile+. The message names the
    # conflicting option.
    class CustomizationsConflictError < ArgumentError
    end
  end
end

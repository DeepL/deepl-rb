# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # A range of the translated text, in characters (Unicode code points, as Ruby indexes
    # strings): +text[range.start...range.end]+.
    class TextRange
      # @return [Integer, nil] Index of the first character of the range.
      attr_reader :start
      # @return [Integer, nil] Index after the last character of the range.
      attr_reader :end

      def initialize(start: nil, end: nil)
        @start = start
        @end = binding.local_variable_get(:end)
      end
    end
  end
end

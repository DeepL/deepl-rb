# Copyright 2026 DeepL SE (https://www.deepl.com)
# Use of this source code is governed by an MIT
# license that can be found in the LICENSE.md file.
# frozen_string_literal: true

module DeepL
  module Resources
    ##
    # Usage of a single language pair. +api_key+ and +api_key_label+ are only set when grouped by
    # key (+-+ and +unknown+ for keys no longer on the account); +usage_date+ is only set when
    # aggregated by day.
    class LanguagePairUsage
      attr_reader :source_language, :target_language, :api_key, :api_key_label, :usage_date,
                  :usage

      def initialize(item)
        @source_language = string_or(item['source_language'], '')
        @target_language = string_or(item['target_language'], '')
        @api_key = string_or(item['api_key'], nil)
        @api_key_label = string_or(item['api_key_label'], nil)
        @usage_date = Utils::TimeParser.parse_optional_utc_time(item['usage_date'])
        @usage = AdminUsageBreakdown.new(item['usage'])
      end

      private

      def string_or(value, default)
        value.is_a?(String) ? value : default
      end
    end

    ##
    # Language pair usage analytics report. +group_by+ is empty when the request had no
    # +group_by+; +language_pair_usages+ is empty for accounts without language pair-level data.
    # +next_page+ is +nil+ on the last page.
    class LanguagePairUsageReport < Base
      attr_reader :group_by, :aggregate_by, :start_date, :end_date, :next_page,
                  :language_pair_usages

      def initialize(data, *args) # rubocop:disable Metrics/AbcSize
        super(*args)
        report = data.is_a?(Hash) ? data['language_pair_usage_report'] : nil
        report = {} unless report.is_a?(Hash)
        @group_by = report['group_by'].is_a?(Array) ? report['group_by'].grep(String) : []
        @aggregate_by = report['aggregate_by'].is_a?(String) ? report['aggregate_by'] : nil
        @start_date = Utils::TimeParser.parse_optional_utc_time(report['start_date'])
        @end_date = Utils::TimeParser.parse_optional_utc_time(report['end_date'])
        @next_page = report['next_page'].is_a?(Integer) ? report['next_page'] : nil
        @language_pair_usages = parse_usages(report['language_pair_usages'])
      end

      private

      def parse_usages(usages)
        return [] unless usages.is_a?(Array)

        usages.grep(Hash).map { |item| LanguagePairUsage.new(item) }
      end
    end
  end
end

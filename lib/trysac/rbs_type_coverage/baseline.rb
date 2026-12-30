# frozen_string_literal: true

require "json"

module Trysac
  module RbsTypeCoverage
    # A saved report that later ones must not fall below.
    class Baseline
      # The outcome for each file, as `{ path:, baseline_coverage:, coverage:, passed: }`.
      ComparisonResult = Struct.new(:per_file) do
        # @return [Boolean] whether every file passed
        def passed?
          per_file.all? { |entry| entry[:passed] }
        end

        # @return [Array<Hash>] the files that did not pass
        def failures
          per_file.reject { |entry| entry[:passed] }
        end
      end

      # Loads a baseline from the JSON of a report.
      #
      # @param source [String, Hash] the JSON text, or the hash `Report#to_h` returns
      # @return [Baseline]
      # @raise [ArgumentError] when it is not a report
      def self.load(source)
        new(JSON.parse(source.is_a?(String) ? source : JSON.generate(source)))
      rescue JSON::ParserError => e
        raise ArgumentError, "Invalid baseline JSON: #{e.message}"
      end

      # Loads a baseline and compares a report with it. See {#compare}.
      #
      # @return [ComparisonResult]
      def self.compare(source, report, **)
        load(source).compare(report, **)
      end

      # @param data [Hash] the parsed JSON of a report
      # @raise [ArgumentError] when it is not a report
      def initialize(data)
        raise ArgumentError, "Baseline data must be a Hash" unless data.is_a?(Hash)
        raise ArgumentError, "Baseline data must contain a 'files' array" unless data["files"].is_a?(Array)

        @coverage = data["files"].to_h { |entry| read_entry(entry) }
      end

      # Compares a report with this baseline. A file passes when its percentage did not go down. A
      # file the baseline does not have, or had without methods, needs the minimum. A file without
      # methods always passes.
      #
      # @param report [Report] the new report
      # @param min_new_file [Float] the minimum percentage of a new file
      # @return [ComparisonResult]
      def compare(report, min_new_file: 60.0)
        ComparisonResult.new(report.files.map { |file| compare_file(file, min_new_file) })
      end

      private

      def read_entry(entry)
        path, coverage = entry.values_at("path", "coverage_percentage") if entry.is_a?(Hash)
        return [path, coverage] if path.is_a?(String) && (coverage.nil? || coverage.is_a?(Numeric))

        raise ArgumentError, "Invalid file entry in the baseline: #{entry.inspect}"
      end

      def compare_file(file, min_new_file)
        before = @coverage[file.path]
        now = file.coverage_percentage
        passed = now.nil? || now >= (before || min_new_file)
        { path: file.path, baseline_coverage: before, coverage: now, passed: passed }
      end
    end
  end
end

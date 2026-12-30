# frozen_string_literal: true

module Trysac
  module RbsTypeCoverage
    # Writes a report as plain text, for a terminal.
    class ReportText
      # The columns after the name.
      COLUMNS = %w[Methods Typed Partial Coverage].freeze

      # @param report [Report]
      def initialize(report)
        @report = report
      end

      # @return [Array<String>] a table by file, a table by class, the problems and the total
      def lines
        [*table("File", @report.files.map { |file| row(file.path, file) }), "",
         *table("Class", @report.classes.map { |type| row(type.name, type) }), "",
         *problems, "Overall coverage: #{percentage(@report.overall_coverage)}"]
      end

      private

      def row(name, item)
        [name, item.total_methods, item.typed_methods, item.partial_methods, percentage(item.coverage_percentage)]
      end

      def table(title, rows)
        width = [title, *rows.map(&:first)].map(&:size).max
        [[title, *COLUMNS], *rows].map do |name, *values|
          [name.ljust(width), *values.map { |value| value.to_s.rjust(8) }].join("  ")
        end
      end

      def problems
        files = @report.files
        files.flat_map(&:missing_methods).map { |name| "missing #{name}" } +
          files.flat_map(&:arity_errors) + @report.stale_signatures +
          @report.unreadable_files.map { |text| "unreadable #{text}" }
      end

      def percentage(value)
        value ? "#{value}%" : "n/a"
      end
    end
  end
end

# frozen_string_literal: true

require "rake"
require_relative "type_coverage"
require_relative "baseline"
require_relative "report_text"

module Trysac
  module RbsTypeCoverage
    # The `types:coverage` Rake task. Requiring this file defines it.
    class CoverageTask
      # Defines the task, which reads its settings from the environment.
      #
      # @return [Rake::Task]
      def self.define
        Rake::Task.define_task("types:coverage") do
          exit 1 unless new(ENV.to_h).passed?
        end
      end

      # @param env [Hash{String => String}] ROOT, MIN, BASELINE_FILE and OUTPUT, all optional
      # @param out [IO] where the report is printed
      def initialize(env, out: $stdout)
        @root = env.fetch("ROOT", Dir.pwd)
        @minimum = Float(env.fetch("MIN", "60.0"))
        @baseline_file = env["BASELINE_FILE"]
        @output = env["OUTPUT"]
        @out = out
      end

      # Measures the code, prints the report and saves it when OUTPUT is set.
      #
      # @return [Boolean] whether every file passed
      # @raise [Errno::ENOENT] when BASELINE_FILE does not exist
      def passed?
        baseline = load_baseline
        report = TypeCoverage.measure(root: @root)
        @out.puts ReportText.new(report).lines
        File.write(@output, report.to_json) if @output
        failures = baseline.compare(report, min_new_file: @minimum).failures
        failures.each { |entry| @out.puts failure_text(entry) }
        failures.empty? && report.unreadable_files.empty?
      end

      private

      def load_baseline
        Baseline.load(@baseline_file ? File.read(@baseline_file) : { files: [] })
      end

      def failure_text(entry)
        limit = entry[:baseline_coverage] ? "its baseline" : "the minimum"
        "FAILED #{entry[:path]}: #{entry[:coverage]}% is below #{limit}, " \
          "#{entry[:baseline_coverage] || @minimum}%"
      end
    end
  end
end

Trysac::RbsTypeCoverage::CoverageTask.define

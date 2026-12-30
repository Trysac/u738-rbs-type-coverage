# frozen_string_literal: true

require "json"

module Trysac
  # Measures how much of a Ruby codebase has RBS or Sorbet signatures.
  module RbsTypeCoverage
    # The result for one method. `status` is `:typed`, `:partial` or `:missing`.
    MethodCoverage = Struct.new(:identifier, :type_name, :line, :status, :arity_error, keyword_init: true) do
      # @return [Hash] the values the JSON report shows
      def to_h
        { identifier: identifier, line: line, status: status }
      end
    end

    # Counts and percentage of a list of methods.
    module Counts
      # @return [Integer] the number of methods
      def total_methods
        method_list.size
      end

      # @return [Integer] the methods with a complete signature
      def typed_methods
        count(:typed)
      end

      # @return [Integer] the methods with `untyped` in the signature
      def partial_methods
        count(:partial)
      end

      # Returns `(typed + partial) / total * 100`, rounded down to one decimal so that only a
      # complete list gives 100.0.
      #
      # @return [Float, nil] nil when there are no methods
      def coverage_percentage
        return nil if total_methods.zero?

        ((typed_methods + partial_methods) * 1000 / total_methods) / 10.0
      end

      # @return [Hash] the counts, with sorted keys
      def counts
        { coverage_percentage: coverage_percentage, partial_methods: partial_methods,
          total_methods: total_methods, typed_methods: typed_methods }
      end

      private

      def count(status)
        method_list.count { |method| method.status == status }
      end
    end

    # The result for one Ruby file.
    class FileCoverage
      include Counts

      # @return [String] the path from the project folder
      attr_reader :path
      # @return [Array<MethodCoverage>] the methods, in the order they are written
      attr_reader :method_list

      # @param path [String] the path from the project folder
      # @param method_list [Array<MethodCoverage>] the methods of the file
      def initialize(path, method_list)
        @path = path
        @method_list = method_list
      end

      # @return [Array<String>] the methods without a signature
      def missing_methods
        method_list.select { |method| method.status == :missing }.map(&:identifier).sort
      end

      # @return [Array<String>] the methods whose signature has another number of parameters
      def arity_errors
        method_list.filter_map(&:arity_error).sort
      end

      # @return [Hash] the values the JSON report shows, with sorted keys
      def to_h
        details = { arity_errors: arity_errors, methods: method_list.map(&:to_h),
                    missing_methods: missing_methods, path: path }
        counts.merge(details).sort.to_h
      end
    end

    # The result for one class or module, in every file that defines it.
    class ClassCoverage
      include Counts

      # @return [String] the full name
      attr_reader :name
      # @return [Array<MethodCoverage>] the methods of the class
      attr_reader :method_list

      # @param name [String] the full name
      # @param method_list [Array<MethodCoverage>] the methods of the class
      def initialize(name, method_list)
        @name = name
        @method_list = method_list
      end

      # @return [Hash] the values the JSON report shows, with sorted keys
      def to_h
        counts.merge(name: name).sort.to_h
      end
    end

    # The coverage of a codebase, by file, class and method.
    class Report
      include Counts

      # @return [Array<FileCoverage>] the Ruby files, by path
      attr_reader :files
      # @return [Array<String>] the signatures no method has
      attr_reader :stale_signatures
      # @return [Array<String>] the files that could not be parsed, with the reason
      attr_reader :unreadable_files

      # @param files [Array<FileCoverage>] the measured files
      # @param stale_signatures [Array<String>] the signatures no method has
      # @param unreadable_files [Array<String>] the files that could not be parsed
      def initialize(files:, stale_signatures: [], unreadable_files: [])
        @files = files.sort_by(&:path)
        @stale_signatures = stale_signatures.sort
        @unreadable_files = unreadable_files.sort
      end

      # @return [Array<MethodCoverage>] the methods of every file
      def method_list
        files.flat_map(&:method_list)
      end

      # @return [Array<ClassCoverage>] the classes and modules with methods, by name
      def classes
        method_list.group_by(&:type_name).sort.map { |name, methods| ClassCoverage.new(name, methods) }
      end

      # @return [Float, nil] the percentage of the whole codebase, nil when it has no methods
      def overall_coverage
        coverage_percentage
      end

      # @return [Hash] the whole report, with sorted keys
      def to_h
        { classes: classes.map(&:to_h), files: files.map(&:to_h), overall_coverage: overall_coverage,
          stale_signatures: stale_signatures, unreadable_files: unreadable_files }
      end

      # @return [String] the report as JSON; the same code always gives the same bytes
      def to_json(*)
        JSON.generate(to_h, *)
      end
    end
  end
end

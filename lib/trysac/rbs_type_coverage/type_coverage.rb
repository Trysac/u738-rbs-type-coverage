# frozen_string_literal: true

require_relative "report"
require_relative "parser/ruby_parser"
require_relative "parser/rbs_reader"

module Trysac
  module RbsTypeCoverage
    # Compares the methods of a codebase with their signatures.
    class TypeCoverage
      # The folders at the root that are not read unless `exclude` says otherwise.
      DEFAULT_EXCLUDE = %w[vendor tmp log spec test].freeze

      # Measures the type coverage of a Ruby codebase.
      #
      # @param root [String] the project folder
      # @param include_private [Boolean] whether private methods are counted
      # @param exclude [Array<String>] folders, relative to the root, that are not read
      # @return [Report]
      # @raise [ArgumentError] when the root is not a folder
      def self.measure(root:, include_private: true, exclude: DEFAULT_EXCLUDE)
        raise ArgumentError, "not a folder: #{root}" unless File.directory?(root)

        new(root.to_s, include_private, exclude).report
      end

      private_class_method :new

      def initialize(root, include_private, exclude)
        @root = root
        @include_private = include_private
        @excluded = exclude.map { |folder| "#{folder.chomp("/")}/" }
        @unreadable = []
      end

      # Reads the files and builds the report.
      #
      # @return [Report]
      def report
        signatures = read_all("rbs") { |file, path| read_signatures(file, path) }.values.flatten
        @signatures = signatures.group_by(&:key)
        code = read_all("rb") { |file, _path| Parser::RubyParser.parse_file(file) }
        Report.new(files: code.map { |path, parsed| grade_file(path, parsed) },
                   stale_signatures: stale(signatures, code.values), unreadable_files: @unreadable)
      end

      private

      # Returns what the block makes of each file, by path. A file that cannot be read is noted.
      def read_all(extension)
        paths = Dir.glob("**/*.#{extension}", base: @root).reject { |path| path.start_with?(*@excluded) }
        paths.sort.each_with_object({}) do |path, found|
          found[path] = yield(File.join(@root, path), path)
        rescue SyntaxError, RBS::ParsingError, SystemCallError, ArgumentError, EncodingError => e
          @unreadable << "#{path}: #{e.message.lines.first.to_s.strip}"
        end
      end

      def read_signatures(file, path)
        Parser::RbsReader.read(File.read(file, encoding: "BOM|UTF-8"), path)
      end

      def grade_file(path, parsed)
        counted = parsed.counted.reject { |method| !@include_private && method.visibility == :private }
        FileCoverage.new(path, counted.map { |method| grade(method) })
      end

      def grade(method)
        signatures = method.signature ? [method.signature] : signatures_of(method)
        MethodCoverage.new(identifier: method.identifier, type_name: method.type_name, line: method.line,
                           status: status(signatures), arity_error: arity_error(method, signatures))
      end

      def signatures_of(method)
        @signatures.fetch(method.key, []).select do |signature|
          Parser.same_kind?(signature.kind, method.kind)
        end
      end

      def status(signatures)
        return :missing if signatures.empty?

        signatures.all?(&:typed) ? :typed : :partial
      end

      def arity_error(method, signatures)
        return if signatures.empty? || signatures.any? { |signature| signature.arity_matches?(method) }

        "arity #{method.identifier}: #{method.arity} in code, #{signatures.first.arities.first} in signature"
      end

      # Lists the signatures of methods the code does not have.
      def stale(signatures, parsed)
        methods = parsed.flat_map(&:counted).group_by(&:key)
        uncounted = parsed.flat_map(&:uncounted)
        left = signatures.reject { |signature| uncounted.include?(signature.key) }
        left.reject { |signature| defined_in?(methods.fetch(signature.key, []), signature) }.map(&:stale_text)
      end

      def defined_in?(methods, signature)
        methods.any? { |method| Parser.same_kind?(signature.kind, method.kind) }
      end
    end
  end
end

# frozen_string_literal: true

require_relative "signature"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Where a definition is written: the names around it and what applies to the next method.
      Scope = Struct.new(:names, :kind, :visibility, :sig, keyword_init: true) do
        # @return [String] the full name of the class or module
        def type_name
          names.empty? ? "Object" : names.join("::")
        end
      end

      # The methods found in a file.
      class MethodList
        # @return [Array<MethodInfo>] the methods that count
        attr_reader :counted
        # @return [Array<Array(String, String)>] the class and name of the ones that do not
        attr_reader :uncounted

        def initialize
          @counted = []
          @uncounted = []
        end

        # Adds a method.
        def add(method)
          @counted << method
        end

        # Adds the names of methods that exist but do not count.
        def skip(scope, names)
          @uncounted.concat(names.map { |name| [scope.type_name, name] })
        end

        # Changes the visibility or the kind of the methods of a class with the given names.
        def update(scope, names, settings, kind: scope.kind)
          own = @counted.select { |method| method.type_name == scope.type_name && method.kind == kind }
          own.select { |method| names.include?(method.name) }.each do |method|
            settings.each { |key, value| method[key] = value }
          end
        end
      end
    end
  end
end

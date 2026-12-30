# frozen_string_literal: true

module Trysac
  module RbsTypeCoverage
    # Reads the methods of Ruby files and the signatures of RBS files.
    module Parser
      # A method written in the code. `arity` counts the required positional parameters and
      # `max_arity` all the positional ones, nil when there is no maximum.
      MethodInfo = Struct.new(:type_name, :name, :kind, :visibility, :arity, :max_arity, :signature, :line,
                              keyword_init: true) do
        # @return [String] `A::B#name` for an instance method and `A::B.name` for any other
        def identifier
          Parser.identifier(type_name, kind, name)
        end

        # @return [Array(String, String)] the class and the name, to find its signatures
        def key
          [type_name, name]
        end
      end

      # A signature. `arities` has the required positional parameters of each overload, nil when
      # an overload accepts anything.
      Signature = Struct.new(:type_name, :name, :kind, :typed, :arities, :file, :line, keyword_init: true) do
        # @return [String] the line the report shows when no method has this signature
        def stale_text
          "stale #{Parser.identifier(type_name, kind, name)} #{file}:#{line}"
        end

        # @return [Array(String, String)] the class and the name, to find its method
        def key
          [type_name, name]
        end

        # Reports whether an overload has the parameters of the method.
        def arity_matches?(method)
          flexible = arities.size > 1 || method.max_arity.nil?
          accepted = method.arity..(flexible ? method.max_arity : method.arity)
          arities.any? { |arity| arity.nil? || accepted.cover?(arity) }
        end
      end

      module_function

      # Returns the name of a method as the report shows it.
      def identifier(type_name, kind, name)
        "#{type_name}#{kind == :instance ? "#" : "."}#{name}"
      end

      # Reports whether a method and a signature are of the same kind. A module function is both an
      # instance method and a method of the module.
      def same_kind?(one, other)
        one == other || [one, other].include?(:singleton_instance)
      end
    end
  end
end

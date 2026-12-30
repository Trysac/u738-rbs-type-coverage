# frozen_string_literal: true

require "prism"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Reads the method names written as literals in the arguments of a call.
      module LiteralNames
        # The name suffixes of the methods each attribute call defines.
        ATTRIBUTES = { attr: [""], attr_reader: [""], attr_writer: ["="], attr_accessor: ["", "="] }.freeze
        # The calls that define methods this library does not count, with the position of the
        # first name they are given.
        GENERATORS = { alias_method: 0, define_method: 0, def_delegators: 1, def_delegator: 1,
                       def_instance_delegators: 1, def_instance_delegator: 1 }.freeze
        # What `RubyParser` does with each of those calls and with the ones that change visibility.
        READERS = {
          **ATTRIBUTES.transform_values { :add_attributes },
          **GENERATORS.transform_values { :add_generated },
          private: :change, public: :change, protected: :change, module_function: :change,
          private_class_method: :hide_class_methods
        }.freeze
        # The calls that build a class or a module, by the constant they are sent to.
        BUILDERS = { "Class" => :new, "Module" => :new, "Struct" => :new, "Data" => :define }.freeze

        module_function

        # Returns the names in `private :a, "b"`, `private(*%i[a b])`, `private def a` and
        # `private attr_reader :a`.
        def in_arguments(call)
          names(call.arguments&.arguments.to_a)
        end

        # Returns the names in a list of nodes.
        def names(nodes)
          nodes.flat_map do |node|
            case node
            when Prism::SymbolNode, Prism::StringNode, Prism::DefNode then [text(node)]
            when Prism::ArrayNode then names(node.elements)
            when Prism::SplatNode then names([node.expression])
            when Prism::CallNode then of_call(node)
            else []
            end
          end
        end

        # Returns the name a symbol, a string or a definition stands for.
        def text(node)
          node.is_a?(Prism::DefNode) ? node.name.to_s : node.unescaped
        end

        # Returns the methods a call defines, for an attribute call, or the names it is given.
        def of_call(call)
          in_arguments(call).product(ATTRIBUTES.fetch(call.name, [""])).map(&:join)
        end

        # Returns the methods made by `define_method`, `alias_method` or a delegator.
        def generated(call)
          in_arguments(call).drop(GENERATORS.fetch(call.name))
        end

        # Returns the methods a Struct or a Data class has for its members.
        def members(node)
          return [] unless builder?(node)

          in_arguments(node).flat_map { |name| [name, "#{name}="] } + %w[initialize new]
        end

        # Reports whether a node is `Class.new`, `Module.new`, `Struct.new` or `Data.define`.
        def builder?(node)
          return false unless node.is_a?(Prism::CallNode) && node.receiver

          BUILDERS[node.receiver.slice.delete_prefix("::")] == node.name
        end
      end
    end
  end
end

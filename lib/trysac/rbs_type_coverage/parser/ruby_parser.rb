# frozen_string_literal: true

require "prism"
require_relative "signature"
require_relative "literal_names"
require_relative "sorbet_signature"
require_relative "method_list"
require_relative "parameter_count"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Lists the methods a Ruby file defines with `def` and the attribute calls.
      #
      # The body of a method is not read: what it defines exists only after a call.
      class RubyParser < Prism::Visitor
        # @param file [String] the path of a Ruby file
        # @return [MethodList] the methods, in the order they are written
        # @raise [SyntaxError] when the file is not valid Ruby
        def self.parse_file(file)
          result = Prism.parse_file(file)
          raise SyntaxError, result.errors.first.message if result.failure?

          new.tap { |parser| result.value.accept(parser) }.found
        end

        def initialize
          super
          @found = MethodList.new
          @scope = Scope.new(names: [], kind: :instance, visibility: :private)
        end

        # @return [MethodList] what was found so far
        attr_reader :found

        # Reads a class, whose parent may be a `Struct.new(...)`.
        def visit_class_node(node)
          enter(names_of(node.constant_path)) do
            @found.skip(@scope, LiteralNames.members(node.superclass))
            visit(node.body)
          end
        end

        # Reads a module.
        def visit_module_node(node)
          enter(names_of(node.constant_path)) { visit(node.body) }
        end

        # Reads `class << self`. The singleton class of another object is left out.
        def visit_singleton_class_node(node)
          enter(@scope.names, :singleton) { visit(node.body) } if node.expression.is_a?(Prism::SelfNode)
        end

        # Reads `Name = Struct.new(...) do ... end` and the like as a class with that name.
        def visit_constant_write_node(node)
          return super unless LiteralNames.builder?(node.value)

          enter(@scope.names + [node.name.to_s]) do
            @found.skip(@scope, LiteralNames.members(node.value))
            visit(node.value.block)
          end
        end

        # Reads statements in order: a `sig` applies only to the statement right below it.
        def visit_statements_node(node)
          node.body.each do |statement|
            sig = SorbetSignature.sig?(statement)
            visit(statement) unless sig
            @scope.sig = sig ? statement : nil
          end
        end

        # Records a method. A definition on an object other than `self` is left out.
        def visit_def_node(node)
          return unless own?(node)

          own = node.receiver.nil?
          add_method(node.name.to_s, node,
                     kind: own ? @scope.kind : :singleton, visibility: own ? @scope.visibility : :public,
                     signature: SorbetSignature.read(@scope.sig, node.parameters), **ParameterCount.of(node.parameters))
        end

        # Records an alias.
        def visit_alias_method_node(node)
          @found.skip(@scope, LiteralNames.names([node.new_name]))
        end

        # Reads the calls that define methods or change their visibility.
        def visit_call_node(node)
          return if LiteralNames.builder?(node)
          return super unless own?(node)

          case LiteralNames::READERS[node.name]
          when :add_attributes then add_attributes(node)
          when :add_generated then add_generated(node)
          when :change then change(node)
          when :hide_class_methods then hide_class_methods(node)
          else super
          end
        end

        private

        def own?(node)
          node.receiver.nil? || node.receiver.is_a?(Prism::SelfNode)
        end

        def enter(names, kind = :instance)
          outer = @scope
          @scope = Scope.new(names: names, kind: kind, visibility: :public)
          yield
        ensure
          @scope = outer
        end

        def names_of(path)
          name = path.slice.gsub(/\s/, "").delete_prefix("self::")
          name.start_with?("::") ? name.split("::").drop(1) : @scope.names + name.split("::")
        end

        def add_method(name, node, **)
          @found.add(MethodInfo.new(type_name: @scope.type_name, name: name, line: node.location.start_line, **))
        end

        def add_attributes(node)
          signature = SorbetSignature.read(@scope.sig, nil)
          signature&.arities = [nil]
          LiteralNames.of_call(node).each do |name|
            arity = name.end_with?("=") ? 1 : 0
            add_method(name, node, kind: @scope.kind, visibility: @scope.visibility, signature: signature,
                                   arity: arity, max_arity: arity)
          end
        end

        # Records the methods made by `define_method`, `alias_method` or a delegator.
        def add_generated(node)
          @found.skip(@scope, LiteralNames.generated(node))
        end

        # Applies `private` and the like to the methods it names, or to the ones below it.
        def change(node)
          settings = node.name == :module_function ? { kind: :singleton_instance } : { visibility: node.name }
          return settings.each { |key, value| @scope[key] = value } unless node.arguments

          visit(node.arguments)
          @found.update(@scope, LiteralNames.in_arguments(node), settings)
        end

        def hide_class_methods(node)
          visit(node.arguments)
          @found.update(@scope, LiteralNames.in_arguments(node), { visibility: :private }, kind: :singleton)
        end
      end
    end
  end
end

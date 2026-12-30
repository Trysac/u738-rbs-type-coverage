# frozen_string_literal: true

require "rbs"
require_relative "signature"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Lists the method and attribute signatures of the classes and modules of an RBS file.
      class RbsReader
        # The name suffixes of the methods an attribute stands for.
        ATTRIBUTES = {
          RBS::AST::Members::AttrReader => [""],
          RBS::AST::Members::AttrWriter => ["="],
          RBS::AST::Members::AttrAccessor => ["", "="]
        }.freeze

        # @param source [String] the text of the file
        # @param file [String] the path the signatures carry
        # @return [Array<Signature>]
        # @raise [RBS::ParsingError] when the text is not valid RBS
        def self.read(source, file)
          _buffer, _directives, declarations = RBS::Parser.parse_signature(source)
          new(file).tap { |reader| reader.add_all(declarations, []) }.with_aliases
        end

        # @param file [String] the path the signatures carry
        def initialize(file)
          @file = file
          @signatures = []
          @aliases = []
        end

        # Adds the signatures of some declarations or members, written inside the given names.
        def add_all(nodes, names)
          nodes.each do |node|
            case node
            when RBS::AST::Declarations::Class, RBS::AST::Declarations::Module
              add_all(node.members, full_names(node.name, names))
            when RBS::AST::Members::MethodDefinition then add_method(node, names)
            when RBS::AST::Members::Alias then @aliases << [node, names.join("::")]
            when *ATTRIBUTES.keys then add_attribute(node, names)
            end
          end
        end

        # Returns the signatures. An alias has the types of the method it names.
        #
        # @return [Array<Signature>]
        def with_aliases
          @aliases.each_with_object(@signatures) do |(member, type_name), found|
            original = original_of(member, type_name)
            found << rename(original, member) if original
          end
        end

        private

        def rename(original, member)
          original.dup.tap do |copy|
            copy.name = member.new_name.to_s
            copy.line = member.location&.start_line
          end
        end

        def original_of(member, type_name)
          key = [type_name, member.old_name.to_s]
          @signatures.find { |signature| signature.key == key && Parser.same_kind?(signature.kind, member.kind) }
        end

        def full_names(name, names)
          own = [*name.namespace.path, name.name].map(&:to_s)
          name.namespace.absolute? ? own : names + own
        end

        def add_method(member, names)
          types = member.overloads.map(&:method_type)
          add(member, names, member.name.to_s, typed: types.none? { |type| untyped_method?(type) },
                                               arities: types.map { |type| arity(type.type) })
        end

        def add_attribute(member, names)
          ATTRIBUTES.fetch(member.class).each do |suffix|
            add(member, names, "#{member.name}#{suffix}", typed: !untyped?(member.type), arities: [suffix.size])
          end
        end

        def add(member, names, name, **)
          @signatures << Signature.new(type_name: names.join("::"), name: name, kind: member.kind,
                                       file: @file, line: member.location&.start_line, **)
        end

        def arity(function)
          return nil if function.is_a?(RBS::Types::UntypedFunction)

          function.required_positionals.size + function.trailing_positionals.size
        end

        def untyped_method?(method_type)
          method_type.type.is_a?(RBS::Types::UntypedFunction) || method_type.each_type.any? { |type| untyped?(type) }
        end

        # Reports whether a type is `untyped` or has it inside, as `Array[untyped]` does.
        def untyped?(type)
          type.is_a?(RBS::Types::Bases::Any) || type.each_type.any? { |inner| untyped?(inner) }
        end
      end
    end
  end
end

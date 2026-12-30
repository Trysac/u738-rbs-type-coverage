# frozen_string_literal: true

require "prism"
require_relative "signature"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Reads the `sig { ... }` block written above a method.
      module SorbetSignature
        module_function

        # Reports whether a node is a call to `sig` with a block.
        def sig?(node)
          node.is_a?(Prism::CallNode) && node.name == :sig && node.block.is_a?(Prism::BlockNode) &&
            (node.receiver.nil? || node.receiver.slice.end_with?("T::Sig::WithoutRuntime"))
        end

        # @param sig [Prism::CallNode, nil] the call to `sig`
        # @param parameters [Prism::ParametersNode, nil] the parameters of the method below it
        # @return [Signature, nil]
        def read(sig, parameters)
          return unless sig

          calls = calls_in(sig.block)
          Signature.new(typed: calls.none? { |call| untyped?(call) }, arities: [arity(calls, parameters)])
        end

        # Returns every call inside a node.
        def calls_in(node)
          inner = node.compact_child_nodes.flat_map { |child| calls_in(child) }
          node.is_a?(Prism::CallNode) ? [node, *inner] : inner
        end

        # Reports whether a call is `T.untyped`.
        def untyped?(call)
          call.name == :untyped && %w[T ::T].include?(call.receiver&.slice)
        end

        # Counts the names in `params(...)`, without the optional, keyword and block parameters.
        def arity(calls, parameters)
          pairs = calls.find { |call| call.name == :params }&.arguments&.arguments.to_a.flat_map(&:compact_child_nodes)
          names = pairs.grep(Prism::AssocNode).map { |pair| pair.key.slice.delete(":") }
          (names - other_names(parameters)).size
        end

        # Returns the names of the parameters that are not required positional ones.
        def other_names(parameters)
          return [] unless parameters

          others = parameters.compact_child_nodes - parameters.requireds - parameters.posts
          others.filter_map { |node| node.name&.to_s if node.respond_to?(:name) }
        end
      end
    end
  end
end

# frozen_string_literal: true

require "prism"

module Trysac
  module RbsTypeCoverage
    module Parser
      # Counts the positional parameters of a method.
      module ParameterCount
        module_function

        # @param parameters [Prism::ParametersNode, nil]
        # @return [Hash] the required ones as `arity` and all of them as `max_arity`, nil when open
        def of(parameters)
          return { arity: 0, max_arity: 0 } unless parameters

          required = parameters.requireds.size + parameters.posts.size
          open = parameters.rest || parameters.keyword_rest.is_a?(Prism::ForwardingParameterNode)
          { arity: required, max_arity: open ? nil : required + parameters.optionals.size }
        end
      end
    end
  end
end

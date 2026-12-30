# frozen_string_literal: true

require_relative "rbs_type_coverage/version"
require_relative "rbs_type_coverage/blank_input_error"
require_relative "rbs_type_coverage/text"

# The namespace of the Trysac factory's Ruby libraries.
module Trysac
  # Measures how much of a Ruby codebase has RBS or Sorbet types, per file, class and method, and fails
  # when the figure goes down
  module RbsTypeCoverage
  end
end

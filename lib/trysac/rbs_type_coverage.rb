# frozen_string_literal: true

require_relative "rbs_type_coverage/version"
require_relative "rbs_type_coverage/type_coverage"
require_relative "rbs_type_coverage/report"
require_relative "rbs_type_coverage/baseline"

# Namespace shared by the gems of this author.
module Trysac
  # Measures how much of a Ruby codebase has RBS or Sorbet signatures.
  module RbsTypeCoverage
  end
end

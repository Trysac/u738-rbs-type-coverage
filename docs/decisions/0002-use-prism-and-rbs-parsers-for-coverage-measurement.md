# Use Prism and RBS parsers for coverage measurement

Status: accepted (generated, pending human review)

## Context

We need to parse Ruby code and RBS signatures to measure type coverage. Writing parsers from scratch is error-prone.

## Decision

Use the Prism gem for Ruby parsing and the RBS gem for RBS signature parsing.

## Consequences

Adds two runtime dependencies. Prism provides accurate Ruby syntax trees; RBS provides official signature parsing. The library remains focused on measurement, not type checking.

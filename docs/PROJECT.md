# Project record

## Objective

Measures how much of a Ruby codebase has RBS or Sorbet types, per file, class and method, and fails when the figure goes down.

## Scope

In scope: `TypeCoverage.measure`, `Report`, `Baseline` and the `types:coverage` Rake task; parsing Ruby with Prism and RBS with the RBS parser; matching methods, including `attr_reader`, `attr_writer`, `attr_accessor`, class methods, private methods and fully qualified nested class names; reporting missing, stale and arity-mismatched signatures; comparing reports against a baseline and minimum coverage.

Out of scope: checking that types are correct, running Steep or Sorbet, and writing signatures.

## Timeline

| Date | Event                                                 |
| ---- | ----------------------------------------------------- |
| 2026 | Repository created from the factory utility template. |

## Effort metrics

Measured values only; a value that has not been measured stays "pending measurement".

| Metric                  | Value               |
| ----------------------- | ------------------- |
| Tokens (input / output) | 5625095 / 244993    |
| Hours (human)           | pending measurement |
| Cost (USD)              | 0.2633              |

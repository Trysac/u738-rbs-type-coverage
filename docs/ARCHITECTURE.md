# Architecture

## Overview

`rbs-type-coverage` reads the Ruby files of a folder with [Prism](https://github.com/ruby/prism) and its `.rbs` files with the [RBS](https://github.com/ruby/rbs) parser. It never loads or runs them. It gives each method its signature, counts, and returns a report.

## Main components

- **`TypeCoverage`**: finds the files, matches methods with signatures and builds the report.
- **`Parser::RubyParser`**: visits the Prism tree and finds the methods, with their class, level, visibility and parameters. It uses `MethodList` (what was found), `LiteralNames` (names written as symbols or strings), `ParameterCount` and `SorbetSignature` (`sig` blocks).
- **`Parser::RbsReader`**: returns the signatures of an RBS file.
- **`Report`**: the result, by file and by class, and its JSON.
- **`Baseline`**: compares a report with a saved one.
- **`ReportText`** and **`CoverageTask`**: the text and the Rake task `types:coverage`.

## Design decisions

- **Static reading**: a method defined while the program runs is not seen. Aliases, delegators and `define_method` are noted only so that their signatures are not called stale.
- **Matching**: by full class name, method name and level (instance or class). A `sig` block belongs only to the statement right after it, and a method that has one does not look for an RBS signature.
- **Partial is covered**: a signature with `untyped` counts in the percentage and is also counted apart.
- **Rounding down**: `100.0` always means every method.
- **Stable output**: files are sorted by path and JSON keys by name, so two runs give the same bytes.
- **No silent gaps**: a file that cannot be parsed is listed in the report, and the Rake task fails.
- **Rake is optional**: the library does not load it. The task exists only when its file is required.

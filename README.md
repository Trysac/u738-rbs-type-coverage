# rbs-type-coverage

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/Trysac/u738-rbs-type-coverage/actions/workflows/ci.yml/badge.svg)](https://github.com/Trysac/u738-rbs-type-coverage/actions/workflows/ci.yml)

Measures how much of a Ruby codebase has RBS or Sorbet types, per file, class and method, and fails when the figure goes down

## Problem

Describe in two or three sentences the concrete problem this utility solves, who hits it, and what
they do today without it. Replace this paragraph when the first real feature lands.

## Install

```ruby
# Gemfile
gem "u738-rbs-type-coverage"
```

Until it is published on RubyGems, point the Gemfile at a release tag:
`gem "u738-rbs-type-coverage", git: "https://github.com/Trysac/u738-rbs-type-coverage", tag: "v0.1.0"`. Requires Ruby 4.0 or newer. No
dependencies outside the Ruby standard library.

## Usage

```ruby
require "trysac/rbs_type_coverage"

# normalize trims surrounding whitespace and lower-cases the text.
Trysac::RbsTypeCoverage::Text.normalize("  Hello World ") # => "hello world"

# Blank input is rejected explicitly instead of returning an empty string.
Trysac::RbsTypeCoverage::Text.normalize("   ") # raises Trysac::RbsTypeCoverage::BlankInputError ("input is blank")
```

## Documentation

- [Architecture](docs/ARCHITECTURE.md) and [decisions](docs/decisions/)
- [Testing](docs/TESTING.md) and [security](docs/SECURITY.md)
- [Project record](docs/PROJECT.md) and [stack](docs/STACK.md)
- [Changelog](CHANGELOG.md) and [contributing guide](CONTRIBUTING.md)

## How to verify

Run `make ci` from the repository root. It runs the same gate as the factory and CI, and it must pass before a pull request.

## License

[MIT](LICENSE) (c) 2026 Miguel Gomez

# rbs-type-coverage

`rbs-type-coverage` measures how much of a Ruby codebase has RBS or Sorbet type signatures. It reports the coverage of each file, class and method, and can fail when the coverage goes down.

## Installation

The gem is not published to RubyGems. Install it from the repository:

```bash
git clone https://github.com/Trysac/u738-rbs-type-coverage.git
cd u738-rbs-type-coverage
gem build library.gemspec
gem install ./u738-rbs-type-coverage-*.gem
```

Or add it to your Gemfile:

```ruby
gem "u738-rbs-type-coverage", github: "Trysac/u738-rbs-type-coverage"
```

It needs Ruby 4.0 or later, and installs `rbs`, `prism` and `rake`.

## Usage

Measure the project in the current folder:

```ruby
require "trysac/rbs_type_coverage"

report = Trysac::RbsTypeCoverage::TypeCoverage.measure(root: ".")
puts report.overall_coverage
puts report.files.flat_map(&:missing_methods)
puts report.stale_signatures
puts report.to_json
```

For a `user.rb` with four methods and a `sig/user.rbs` that types three of them, this prints `75.0`, then the method without a signature, such as `User#email`, then the signatures without a method, such as `stale User#old sig/user.rbs:5`, and last the whole report.

### Coverage formula

```text
coverage = (typed + partial) / methods * 100
```

- **typed**: the method has a signature without `untyped` or `T.untyped`.
- **partial**: the method has a signature with `untyped` or `T.untyped` anywhere in it, also in a block or in one of its overloads.
- **missing**: the method has no signature.

A method with a partial signature counts as covered. The report gives the partial methods apart, so you can follow them. The percentage is rounded down to one decimal: only a file with every method covered has `100.0`. A file or a project without methods has `null`, not `100`.

### What counts as a method

- `def`, in classes, modules, `class << self` and the block of a `Struct.new`, `Data.define`, `Class.new` or `Module.new` with a name. A method outside every class belongs to `Object`.
- `attr_reader` and `attr_writer` count as one method for each name, and `attr_accessor` as two.
- A signature is a `sig` block right above the method, or one in any `.rbs` file with the same class, name and level. `class A::B` and `B` nested in `A` have the same name, `A::B`.
- Private methods count. Leave them out with `include_private: false`.
- Aliases, delegators and `define_method` do not count, but their signatures are not reported as stale.

The folders `vendor`, `tmp`, `log`, `spec` and `test` of the root are left out. Pass `exclude:` to choose others.

### Rake task

Add this to your Rakefile:

```ruby
require "trysac/rbs_type_coverage/rake_task"
```

Then run it:

```bash
rake types:coverage
```

The task prints a table of files and classes, the methods without a signature, the stale signatures and the methods whose number of required positional parameters is not the one in the signature. It exits with 1 when a file is below the minimum or cannot be parsed. These environment variables change it:

| Variable | Meaning | Default |
| --- | --- | --- |
| `ROOT` | the folder to measure | `.` |
| `MIN` | the lowest coverage of a file | `60.0` |
| `OUTPUT` | a file where the JSON report is saved | none |
| `BASELINE_FILE` | a saved report to compare with | none |

### Baseline

Save a report once, and commit it:

```bash
rake types:coverage OUTPUT=types_baseline.json
```

From then on a file fails when it goes below its own baseline, and `MIN` is only for the new files:

```bash
rake types:coverage BASELINE_FILE=types_baseline.json
```

The same comparison in Ruby:

```ruby
require "trysac/rbs_type_coverage"

report = Trysac::RbsTypeCoverage::TypeCoverage.measure(root: ".")
baseline = Trysac::RbsTypeCoverage::Baseline.load(File.read("types_baseline.json"))
result = baseline.compare(report, min_new_file: 60.0)
puts result.passed? ? "No file went down" : result.failures
```

## Public API

- `TypeCoverage.measure(root:, include_private: true, exclude: TypeCoverage::DEFAULT_EXCLUDE)` returns a `Report`. It raises `ArgumentError` when `root` is not a folder.
- `Report` has `files`, `classes`, `method_list`, `stale_signatures`, `unreadable_files`, `overall_coverage`, `to_h` and `to_json`. The JSON is ordered by path, and two runs on the same files give the same bytes.
- `Baseline.load(source)` takes the JSON or the hash of a report and raises `ArgumentError` for anything else. `Baseline#compare(report, min_new_file: 60.0)` returns a result with `passed?` and `failures`. `Baseline.compare(source, report)` does both.
- The Rake task `types:coverage`. It exists only after you require `trysac/rbs_type_coverage/rake_task`.

All of them are in `Trysac::RbsTypeCoverage`.

## Limits

- It does not check that the types are correct, and does not run Steep or Sorbet.
- It compares only the number of required positional parameters. A method is fine when one of its overloads fits.
- It reads what is written in the files. Methods made while the program runs are not seen, and `.rbi` files are not read.
- Files that are not valid Ruby or RBS are listed in `unreadable_files` and are not in the figures.

## How to verify

```bash
bundle install
ruby scripts/check.rb
```

This runs the formatter, the linter, the specs and the build of the gem. The specs run every example of the sections Usage, Rake task and Baseline as it is written here. The installation commands are not run by the specs.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Security](docs/SECURITY.md)
- [Testing](docs/TESTING.md)

## License

MIT

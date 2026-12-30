# Testing

Run every check, as the pipeline does:

```bash
bundle install
ruby scripts/check.rb
```

Run only the specs:

```bash
bundle exec rspec
```

The specs write small Ruby and RBS projects in temporary folders and measure them. SimpleCov asks for at least 80 % of the lines of `lib/`.

- `type_coverage_spec.rb`: RBS and Sorbet signatures, `untyped`, attributes, class methods, private methods, names, stale signatures, number of parameters, and which files are read.
- `report_spec.rb`: order, JSON, classes, rounding and the empty project.
- `baseline_spec.rb`: files that go down, stay or are new, and damaged baselines.
- `rake_task_spec.rb`: starts Rake as a separate process and reads its output and exit code.
- `readme_spec.rb`: runs the examples of the sections Usage, Rake task and Baseline of the README. The installation commands are not run.

Not tested: large projects, and the speed.

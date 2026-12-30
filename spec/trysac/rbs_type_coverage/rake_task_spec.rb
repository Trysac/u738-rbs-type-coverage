# frozen_string_literal: true

require "spec_helper"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

# Each example starts Rake as a separate process.
RSpec.describe "Rake task types:coverage" do
  around do |example|
    Dir.mktmpdir do |folder|
      root = folder
      File.write(File.join(root, "Rakefile"), 'require "trysac/rbs_type_coverage/rake_task"')
      Dir.chdir(root) { example.run }
    end
  end

  def rake(**env)
    library = File.expand_path("../../../lib", __dir__)
    Open3.capture2e(env.transform_keys(&:to_s), RbConfig.ruby, "-I", library, "-rrake",
                    "-e", "Rake.application.run", "types:coverage")
  end

  def write_code(typed:, missing: 0)
    methods = Array.new(typed) { |index| "  sig { void }\n  def t#{index} = 1\n" } +
              Array.new(missing) { |index| "  def m#{index} = 1\n" }
    File.write("a.rb", "class A\n#{methods.join}end\n")
  end

  it "prints a table and exits 0 when every file reaches the minimum" do
    write_code(typed: 3, missing: 1)
    output, status = rake

    expect(output).to match(/^File +Methods +Typed +Partial +Coverage$/).and match(/^a\.rb +4 +3 +0 +75\.0%$/)
    expect(output).to match(/^A +4 +3 +0 +75\.0%$/).and include("missing A#m0", "Overall coverage: 75.0%")
    expect(status.exitstatus).to eq(0)
  end

  it "exits 1 below the minimum and says which file" do
    write_code(typed: 3, missing: 1)
    output, status = rake(MIN: "80")

    expect(output).to include("FAILED a.rb: 75.0% is below the minimum, 80.0%")
    expect(status.exitstatus).to eq(1)
  end

  it "saves a baseline with OUTPUT and fails when the coverage goes below it" do
    write_code(typed: 4)
    rake(OUTPUT: "types.json")
    write_code(typed: 3, missing: 1)
    output, status = rake(BASELINE_FILE: "types.json")

    expect(output).to include("FAILED a.rb: 75.0% is below its baseline, 100.0%")
    expect(status.exitstatus).to eq(1)
  end

  it "prints stale signatures, arity errors and n/a for a file without methods" do
    write_code(typed: 1)
    File.write("b.rb", "class B\n  def b(x) = 1\nend")
    File.write("c.rb", "")
    File.write("b.rbs", "class B\n  def b: () -> void\n  def old: () -> void\nend")

    expect(rake.first).to include("arity B#b: 1 in code, 0 in signature", "stale B#old b.rbs:3")
      .and match(%r{^c\.rb +0 +0 +0 +n/a$})
  end

  it "fails when a file cannot be parsed or the baseline does not exist" do
    write_code(typed: 1)
    expect(rake(BASELINE_FILE: "none.json").last.exitstatus).to eq(1)

    File.write("bad.rb", "class")
    output, status = rake
    expect(output).to include("unreadable bad.rb: ")
    expect(status.exitstatus).to eq(1)
  end

  it "does not load Rake with the library" do
    library = File.expand_path("../../../lib", __dir__)
    script = 'require "trysac/rbs_type_coverage"; print defined?(Rake).inspect'
    output, = Open3.capture2e(RbConfig.ruby, "-I", library, "-e", script)
    expect(output).to eq("nil")
  end
end

# frozen_string_literal: true

require "spec_helper"

RSpec.describe Trysac::RbsTypeCoverage::Report do
  def method_of(type, name, status)
    Trysac::RbsTypeCoverage::MethodCoverage.new(identifier: "#{type}##{name}", type_name: type, line: 1, status: status)
  end

  def file(path, *methods)
    Trysac::RbsTypeCoverage::FileCoverage.new(path, methods)
  end

  let(:files) do
    [file("b.rb", method_of("B", "x", :typed), method_of("A", "z", :partial)),
     file("a.rb", method_of("A", "y", :missing))]
  end

  it "orders the JSON by path and gives identical bytes in two runs" do
    first = described_class.new(files: files)
    second = described_class.new(files: files.reverse)

    expect(first.to_json).to eq(second.to_json)
    expect(JSON.parse(first.to_json)["files"].map { |entry| entry["path"] }).to eq(%w[a.rb b.rb])
  end

  it "reports an empty project as null and not 100" do
    expect(described_class.new(files: []).to_json).to include('"overall_coverage":null')
    expect(file("a.rb").coverage_percentage).to be_nil
  end

  it "adds up a class across its files" do
    classes = described_class.new(files: files).classes.map(&:to_h)

    expect(classes).to eq(
      [{ coverage_percentage: 50.0, name: "A", partial_methods: 1, total_methods: 2, typed_methods: 0 },
       { coverage_percentage: 100.0, name: "B", partial_methods: 0, total_methods: 1, typed_methods: 1 }]
    )
  end

  it "lists every method of a file with its line and status" do
    entry = described_class.new(files: files).to_h[:files].last
    expect(entry[:methods]).to eq([{ identifier: "B#x", line: 1, status: :typed },
                                   { identifier: "A#z", line: 1, status: :partial }])
  end

  it "does not round up to 100.0" do
    methods = Array.new(2999) { |index| method_of("A", "m#{index}", :typed) }
    expect(file("a.rb", *methods, method_of("A", "last", :missing)).coverage_percentage).to eq(99.9)
  end
end

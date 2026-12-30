# frozen_string_literal: true

require "spec_helper"

RSpec.describe Trysac::RbsTypeCoverage::Baseline do
  # Builds a report of one file with the given number of typed methods out of 100, or no methods.
  def report(typed)
    methods = Array.new(typed ? 100 : 0) do |index|
      Trysac::RbsTypeCoverage::MethodCoverage.new(identifier: "A#m#{index}", type_name: "A", line: 1,
                                                  status: index < typed ? :typed : :missing)
    end
    Trysac::RbsTypeCoverage::Report.new(files: [Trysac::RbsTypeCoverage::FileCoverage.new("a.rb", methods)])
  end

  let(:empty) { Trysac::RbsTypeCoverage::Report.new(files: []) }

  it "makes Baseline.compare fail for a file that goes from 80.0 to 79.0" do
    result = described_class.compare(report(80).to_json, report(79))

    expect(result).not_to be_passed
    expect(result.failures).to eq([{ path: "a.rb", baseline_coverage: 80.0, coverage: 79.0, passed: false }])
  end

  it "passes a file that stays the same or goes up, even below the minimum" do
    expect(described_class.compare(report(20).to_json, report(20))).to be_passed
    expect(described_class.compare(report(20).to_json, report(21))).to be_passed
  end

  it "asks a new file for 60.0, or for the minimum it is given" do
    baseline = described_class.load(empty.to_json)

    expect(baseline.compare(report(60))).to be_passed
    expect(baseline.compare(report(59))).not_to be_passed
    expect(baseline.compare(report(59), min_new_file: 50.0)).to be_passed
  end

  it "passes a file without methods, before or after" do
    expect(described_class.compare(report(80).to_json, report(nil))).to be_passed
    expect(described_class.compare(report(nil).to_json, report(60))).to be_passed
    expect(described_class.compare(report(nil).to_json, report(59))).not_to be_passed
  end

  it "loads the hash of a report" do
    expect(described_class.load(report(80).to_h).compare(report(79))).not_to be_passed
  end

  it "refuses what is not a report" do
    sources = ["{", "[]", "{}", '{"files":[1]}', '{"files":[{"path":"a.rb","coverage_percentage":"high"}]}']
    sources.each { |source| expect { described_class.load(source) }.to raise_error(ArgumentError) }
  end
end

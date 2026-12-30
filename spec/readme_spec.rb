# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rbconfig"
require "tmpdir"

# Runs the examples of the README as they are written, in a small project.
RSpec.describe "README examples" do
  around do |example|
    Dir.mktmpdir do |folder|
      FileUtils.mkdir_p(File.join(folder, "sig"))
      File.write(File.join(folder, "user.rb"),
                 "class User\n  def id = 1\n  def name = 2\n  def age = 3\n  def email = 4\nend\n")
      File.write(File.join(folder, "sig/user.rbs"), <<~RBS)
        class User
          def id: () -> Integer
          def name: () -> String
          def age: () -> Integer
          def old: () -> void
        end
      RBS
      Dir.chdir(folder) { example.run }
    end
  end

  # The code blocks between "Usage" and "Public API", as pairs of language and code.
  def examples
    readme = File.read(File.expand_path("../README.md", __dir__), encoding: "UTF-8")
    readme.split("## Usage").last.split("## Public API").first.scan(/^```(ruby|bash)\n(.*?)^```$/m)
  end

  def ruby(*)
    Open3.capture2e(RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), *)
  end

  # Runs an example and returns what it prints. The line for the Rakefile is saved there.
  def run_example(language, code)
    return ruby("-rrake", "-e", "Rake.application.run", *code.split.drop(1)) if language == "bash"
    return ruby("-e", code) unless code.include?("rake_task")

    File.write("Rakefile", code)
    ["", nil]
  end

  it "prints what the README says, in order" do
    outputs = examples.map { |language, code| run_example(language, code) }

    expect(outputs.filter_map { |_, status| status&.exitstatus }).to eq([0, 0, 0, 0, 0])
    expect(outputs.first.first.lines(chomp: true).first(3))
      .to eq(["75.0", "User#email", "stale User#old sig/user.rbs:5"])
    expect(outputs.last.first).to eq("No file went down\n")
  end
end

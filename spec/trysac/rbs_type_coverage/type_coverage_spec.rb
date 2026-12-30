# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe Trysac::RbsTypeCoverage::TypeCoverage do
  # Measures a project with the given files. The names are paths, such as "sig/user.rbs".
  def measure(files, **)
    Dir.mktmpdir do |root|
      files.each do |path, text|
        target = File.join(root, path)
        FileUtils.mkdir_p(File.dirname(target))
        File.write(target, text)
      end
      described_class.measure(root: root, **)
    end
  end

  def statuses(ruby, rbs = "")
    measure({ "a.rb" => ruby, "sig/a.rbs" => rbs }).method_list.to_h { |method| [method.identifier, method.status] }
  end

  def problems(ruby, rbs)
    report = measure({ "a.rb" => ruby, "sig/a.rbs" => rbs })
    report.files.flat_map(&:arity_errors) + report.stale_signatures
  end

  describe "RBS signatures" do
    let(:user) { "class User\n  def id = 1\n  def name = 2\n  def age = 3\n  def email = 4\nend\n" }

    it "reports 75.0 and lists User#email when 3 of 4 methods have a signature" do
      rbs = "class User\n  def id: () -> Integer\n  def name: () -> String\n  def age: () -> Integer\nend\n"
      report = measure({ "user.rb" => user, "sig/user.rbs" => rbs })

      expect(report.overall_coverage).to eq(75.0)
      expect(report.files.first.missing_methods).to eq(["User#email"])
    end

    it "counts def name: () -> untyped as 0 typed and 1 partial" do
      report = measure({ "a.rb" => "class User\n  def name = 1\nend", "a.rbs" => <<~RBS })
        class User
          def name: () -> untyped
        end
      RBS

      expect([report.typed_methods, report.partial_methods, report.overall_coverage]).to eq([0, 1, 100.0])
    end

    it "finds untyped inside other types, in blocks and in any overload" do
      ruby = "class A\n  def a = 1\n  def b = 1\n  def c = 1\n  def d = 1\nend"
      rbs = "class A\n  def a: () -> Array[untyped]\n  def b: () { (untyped) -> void } -> void\n  " \
            "def c: () -> Integer | () -> untyped\n  def d: (?) -> Integer\nend"

      expect(statuses(ruby, rbs).values).to eq(%i[partial partial partial partial])
    end

    it "gives an alias the types of its method" do
      rbs = "class A\n  alias b a\n  def a: () -> Integer\nend"
      expect(statuses("class A\n  def a = 1\n  def b = 1\nend", rbs).values).to eq(%i[typed typed])
    end

    it "matches def self?.x with both forms of a module function" do
      ruby = "module A\n  def self.a = 1\n  module_function\n  def b = 1\nend"
      expect(statuses(ruby, "module A\n  def self?.a: () -> Integer\n  def self?.b: () -> Integer\nend"))
        .to eq("A.a" => :typed, "A.b" => :typed)
    end
  end

  describe "Sorbet signatures" do
    it "counts sig { returns(String) } right above the method as typed and T.untyped as partial" do
      ruby = "class A\n  sig { returns(String) }\n  def a = 1\n  sig { returns(T.untyped) }\n  def b = 1\nend"
      expect(statuses(ruby)).to eq("A#a" => :typed, "A#b" => :partial)
    end

    it "does not give the signature to the next method" do
      ruby = "class A\n  sig { returns(String) }\n  def a = 1\n  def b = 1\nend"
      expect(statuses(ruby)).to eq("A#a" => :typed, "A#b" => :missing)
    end

    it "reads the signature of an attribute and of a private definition" do
      ruby = "class A\n  sig { returns(String) }\n  attr_reader :a\n  sig { void }\n  private def b = 1\nend"
      expect(statuses(ruby)).to eq("A#a" => :typed, "A#b" => :typed)
    end

    it "compares the required positional parameters" do
      ruby = "class A\n  sig { params(a: Integer, b: Integer, c: Integer).void }\n  def a(a, b = 1, c: 2) = 1\n  " \
             "sig { params(x: Integer).void }\n  def b(x, y) = 1\nend"
      expect(problems(ruby, "")).to eq(["arity A#b: 2 in code, 1 in signature"])
    end
  end

  describe "the methods that count" do
    it "counts attr_accessor :name as 2 methods and attr_reader as 1, and matches their RBS forms" do
      ruby = "class A\n  attr_accessor :name\n  attr_reader :id\n  attr_writer :key\nend"
      rbs = "class A\n  attr_accessor name: String\n  attr_reader id: Integer\n  attr_writer key: String\nend"

      expect(statuses(ruby, rbs))
        .to eq("A#name" => :typed, "A#name=" => :typed, "A#id" => :typed, "A#key=" => :typed)
    end

    it "matches def self.x and class << self with def self.x in RBS" do
      ruby = "class A\n  def self.x = 1\n  class << self\n    def y = 1\n  end\nend"
      expect(statuses(ruby, "class A\n  def self.x: () -> Integer\n  def self.y: () -> Integer\nend"))
        .to eq("A.x" => :typed, "A.y" => :typed)
    end

    it "gives class A::B the same full name A::B as the nested form" do
      ruby = "class A::B\n  def a = 1\nend\nmodule A\n  class B\n    def b = 1\n  end\n  " \
             "class ::C\n    def c = 1\n  end\nend"
      rbs = "module A\n  class B\n    def a: () -> Integer\n  end\nend\nclass A::B\n  def b: () -> Integer\nend"

      expect(statuses(ruby, rbs)).to eq("A::B#a" => :typed, "A::B#b" => :typed, "C#c" => :missing)
    end

    context "with every way to write private" do
      let(:ruby) do
        <<~RUBY
          class A
            def a = 1
            def b = 1
            private :b
            private def c = 1
            private attr_reader :d
            def self.e = 1
            private_class_method :e
            private
            def f = 1
            def self.g = 1
          end
        RUBY
      end

      def names(**)
        measure({ "a.rb" => ruby }, **).method_list.map(&:identifier)
      end

      it "counts private methods, and leaves them out with include_private: false" do
        expect(names).to eq(%w[A#a A#b A#c A#d A.e A#f A.g])
        expect(names(include_private: false)).to eq(%w[A#a A.g])
      end
    end

    it "leaves out methods of other objects and names methods outside a class Object" do
      ruby = "def a = 1\nother = Object.new\ndef other.b = 1\nclass << other\n  def c = 1\nend"
      expect(statuses(ruby, "class Object\n  def a: () -> Integer\nend")).to eq("Object#a" => :typed)
    end

    it "reads the methods in the block of a Struct" do
      ruby = "A = Struct.new(:id) do\n  def a = 1\nend"
      rbs = "class A\n  attr_accessor id: Integer\n  def a: () -> Integer\nend"

      expect(statuses(ruby, rbs)).to eq("A#a" => :typed)
      expect(problems(ruby, rbs)).to be_empty
    end
  end

  describe "signatures that do not match the code" do
    it "lists a signature without a method once, with its file and line" do
      rbs = "class User\n  def a: () -> Integer\n\n  # Gone.\n  def old: () -> Integer | () -> String\nend"
      report = measure({ "a.rb" => "class User\n  def a = 1\nend", "b.rb" => "", "sig/user.rbs" => rbs })

      expect(report.stale_signatures).to eq(["stale User#old sig/user.rbs:5"])
    end

    it "lists them for a project without Ruby files" do
      expect(measure({ "a.rbs" => "class A\n  def a: () -> void\nend" }).stale_signatures).to eq(["stale A#a a.rbs:2"])
    end

    it "does not list aliases, delegators and define_method" do
      ruby = "class A\n  alias a b\n  alias_method :c, :b\n  define_method(:d) { 1 }\n  def_delegators :@x, :e\nend"
      rbs = "class A\n  def a: () -> void\n  def c: () -> void\n  def d: () -> void\n  def e: () -> void\nend"
      expect(problems(ruby, rbs)).to be_empty
    end

    it "reports another number of required parameters" do
      expect(problems("class User\n  def rename(a, b) = 1\nend", "class User\n  def rename: (String) -> void\nend"))
        .to eq(["arity User#rename: 2 in code, 1 in signature"])
    end

    it "counts the required parameters after an optional one or a splat" do
      ruby = "class A\n  def a(x, y = 1, z) = 1\n  def b(*x, y) = 1\nend"
      rbs = "class A\n  def a: (Integer, ?Integer, Integer) -> void\n  def b: (*Integer, Integer) -> void\nend"
      expect(problems(ruby, rbs)).to be_empty
    end

    it "accepts a signature with any parameters and overloads the method can take" do
      ruby = "class A\n  def a(x) = 1\n  def b(x = 1) = 1\n  def c(*x) = 1\nend"
      rbs = "class A\n  def a: (?) -> void\n  def b: () -> void | (Integer) -> void\n  def c: (Integer) -> void\nend"
      expect(problems(ruby, rbs)).to be_empty
    end
  end

  describe "the files that are read" do
    it "leaves out vendor, tmp, log, spec and test at the root only" do
      files = %w[vendor/a.rb tmp/a.rb log/a.rb spec/a.rb test/a.rb lib/log/a.rb testing/a.rb]
      report = measure(files.to_h { |path| [path, "def a = 1"] })
      expect(report.files.map(&:path)).to eq(%w[lib/log/a.rb testing/a.rb])
    end

    it "takes other folders to leave out" do
      report = measure({ "spec/a.rb" => "", "lib/a.rb" => "" }, exclude: ["lib/"])
      expect(report.files.map(&:path)).to eq(["spec/a.rb"])
    end

    it "reads a folder with glob characters in its name" do
      Dir.mktmpdir do |parent|
        root = File.join(parent, "[a]{b}")
        Dir.mkdir(root)
        File.write(File.join(root, "a.rb"), "def a = 1")
        expect(described_class.measure(root: root).total_methods).to eq(1)
      end
    end

    it "names the files that are not valid Ruby or RBS and measures the others" do
      report = measure({ "a.rb" => "class", "b.rb" => "def b = 1", "c.rbs" => "clas A" })

      expect(report.files.map(&:path)).to eq(["b.rb"])
      expect(report.unreadable_files).to match([start_with("a.rb: "), start_with("c.rbs: ")])
    end

    it "refuses a root that is not a folder" do
      expect { described_class.measure(root: "no/such/folder") }.to raise_error(ArgumentError, %r{no/such/folder})
    end
  end
end

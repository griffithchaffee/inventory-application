# frozen_string_literal: true

load(Application.root.join("bin", "parens").to_s)

module Application
  class ParenthesisCheckerTest < TestCase
    def test_adds_parentheses_to_calls_with_arguments
      source = <<~RUBY
        require "yaml"
        attr_reader :a, :b
        group :test do
          gem "minitest"
        end
        list.each &block
        call_without_arguments
        self.value = 1
        total = a + b
        raise ArgumentError, "kept by rubyfmt"
        already(:ok)
      RUBY
      expected = <<~RUBY
        require("yaml")
        attr_reader(:a, :b)
        group(:test) do
          gem("minitest")
        end
        list.each(&block)
        call_without_arguments
        self.value = 1
        total = a + b
        raise ArgumentError, "kept by rubyfmt"
        already(:ok)
      RUBY

      assert_equal(expected, checker(source).fixed_source)
      assert_equal(5, checker(source).offenses.size)
    end

    def test_preserves_non_ascii_source
      source = "puts \"Café\", 1\n"

      assert_equal("puts(\"Café\", 1)\n", checker(source).fixed_source)
    end

    def test_project_has_no_offenses
      offenses = ParenthesisChecker.default_files.sum do |file|
        checker(File.read(file)).offenses.size
      end

      assert_equal(0, offenses)
    end

    private

    def checker(source)
      ParenthesisChecker.new(source: source).tap { |instance| Prism.parse(source).value.accept(instance) }
    end
  end
end

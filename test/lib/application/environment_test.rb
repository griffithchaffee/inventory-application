# frozen_string_literal: true

module Application
  class EnvironmentTest < TestCase
    def test_predicates
      environment = Environment.new(name: :development)

      assert_predicate(environment, :development?)
      refute_predicate(environment, :test?)
      refute_predicate(environment, :production?)
    end

    def test_conversions_and_equality
      environment = Environment.new(name: "test")

      assert_equal("test", environment.to_s)
      assert_equal(:test, environment.to_sym)
      assert_equal(environment, "test")
      assert_equal(environment, :test)
    end

    def test_unknown_name_raises
      error = assert_raises(ArgumentError) { Environment.new(name: "staging") }
      assert_includes(error.message, "staging")
    end

    def test_name_is_not_writable
      refute_respond_to(Environment.new(name: "test"), :name=)
    end
  end
end

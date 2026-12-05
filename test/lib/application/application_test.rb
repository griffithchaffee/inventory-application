# frozen_string_literal: true

module Application
  class ApplicationTest < TestCase
    def test_booted
      assert_predicate(Application, :booted?)
      assert_same(Application, Application.boot!)
    end

    def test_dotenv_files_in_precedence_order_without_local_in_test
      expected = %w[.env.test.local .env.test .env].map { |file|
        Application.root.join("config", file).to_s
      }

      assert_equal(expected, Application.dotenv_files)
    end

    def test_dotenv_files_include_local_outside_test
      with_singleton_method(Application, :env, -> { Environment.new(name: "development") }) do
        expected = %w[.env.development.local .env.development .env.local .env]

        assert_equal(expected.map { |file| Application.root.join("config", file).to_s }, Application.dotenv_files)
      end
    end

    def test_version
      assert_match(/\A\d+\.\d+\.\d+\z/, Application.version.to_s)
    end
  end
end

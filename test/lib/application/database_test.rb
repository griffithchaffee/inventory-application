# frozen_string_literal: true

module Application
  class DatabaseTest < TestCase
    def test_configurations_drop_default_and_evaluate_erb
      with_env(DATABASE_URL: nil, APP_DB_HOST: "db.internal") do
        configurations = database("development").configurations

        assert_equal(%w[development test production], configurations.keys)
        assert_equal("db.internal", configurations.dig("development", "host"))
        assert_equal("inventory_development", configurations.dig("development", "database"))
      end
    end

    def test_database_url_applies_only_to_current_environment
      with_env(DATABASE_URL: "postgres://example/other") do
        configurations = database("development").configurations

        assert_equal("postgres://example/other", configurations.dig("development", "url"))
        assert_nil(configurations.dig("test", "url"))
      end
    end

    def test_production_requires_database_url
      with_env(DATABASE_URL: nil) do
        assert_raises(KeyError) { database("production").configurations }
      end
    end

    def test_available
      assert_predicate(Application.database, :available?)
    end

    private

    def database(name)
      Database.new(env: Environment.new(name: name), path: Application.paths.config.join("database.yml"))
    end
  end
end

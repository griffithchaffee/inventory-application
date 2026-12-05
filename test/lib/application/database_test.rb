# frozen_string_literal: true

module Application
  class DatabaseTest < TestCase
    MULTIPLE = <<~YAML
      default: &default
        adapter: postgresql
      development:
        primary:
          <<: *default
          database: app_development
        analytics:
          <<: *default
          database: analytics_development
          migrations_paths: db/custom_migrate
        cache:
          <<: *default
          database: cache_development
      production:
        primary:
          <<: *default
          database: app_production
        analytics:
          <<: *default
          database: analytics_production
    YAML

    FLAT = <<~YAML
      development:
        adapter: postgresql
        database: flat_development
    YAML

    def test_configurations_drop_default_and_evaluate_erb
      with_env(DATABASE_URL: nil, APP_DB_HOST: "db.internal") do
        configurations = database("development").configurations

        assert_equal(%w[development test production], configurations.keys)
        assert_equal("db.internal", configurations.dig("development", "primary", "host"))
        assert_equal("inventory_development", configurations.dig("development", "primary", "database"))
      end
    end

    def test_flat_environment_block_is_the_primary_database
      with_database_yml(FLAT) do |path|
        database = database("development", path: path)

        assert_equal(%w[primary], database.names)
        assert_equal("flat_development", database.configuration.fetch("database"))
      end
    end

    def test_names_list_databases_primary_first
      with_database_yml(MULTIPLE) do |path|
        database = database("development", path: path)

        assert_equal(%w[primary analytics cache], database.names)
        assert_equal("primary", database.primary_name)
        assert_equal("analytics_development", database.configuration(:analytics).fetch("database"))
      end
    end

    def test_db_config_resolves_each_database
      with_database_yml(MULTIPLE) do |path|
        database = database("development", path: path)

        assert_equal("app_development", database.db_config.database)
        assert_equal("cache_development", database.db_config(:cache).database)
        assert_equal("development", database.db_config("cache").env_name)
      end
    end

    def test_unknown_database_lists_valid_names
      with_database_yml(MULTIPLE) do |path|
        error = assert_raises(KeyError) { database("development", path: path).db_config(:missing) }

        assert_includes(error.message, "\"missing\"")
        assert_includes(error.message, "[\"primary\", \"analytics\", \"cache\"]")
      end
    end

    def test_unknown_environment_lists_valid_environments
      with_database_yml(FLAT) do |path|
        error = assert_raises(KeyError) { database("test", path: path).names }

        assert_includes(error.message, "[\"development\"]")
      end
    end

    def test_migrations_and_schema_paths_follow_rails_naming
      with_database_yml(MULTIPLE) do |path|
        database = database("development", path: path)

        assert_equal(Application.paths.db.join("migrate"), database.migrations_path)
        assert_equal(Application.paths.db.join("cache_migrate"), database.migrations_path(:cache))
        assert_equal(Pathname.new("db/custom_migrate"), database.migrations_path(:analytics))
        assert_equal(Application.paths.db.join("schema.rb"), database.schema_path)
        assert_equal(Application.paths.db.join("cache_schema.rb"), database.schema_path(:cache))
      end
    end

    def test_database_url_applies_only_to_current_environment
      with_env(DATABASE_URL: "postgres://example/other") do
        configurations = database("development").configurations

        assert_equal("postgres://example/other", configurations.dig("development", "primary", "url"))
        assert_nil(configurations.dig("test", "primary", "url"))
      end
    end

    def test_named_database_url_applies_to_its_database
      with_database_yml(MULTIPLE) do |path|
        with_env(DATABASE_URL: nil, ANALYTICS_DATABASE_URL: "postgres://example/analytics") do
          configurations = database("development", path: path).configurations

          assert_equal("postgres://example/analytics", configurations.dig("development", "analytics", "url"))
          assert_nil(configurations.dig("development", "primary", "url"))
          assert_nil(configurations.dig("production", "analytics", "url"))
        end
      end
    end

    def test_production_requires_database_url
      with_env(DATABASE_URL: nil) do
        assert_raises(KeyError) { database("production").configurations }
      end
    end

    def test_production_requires_a_url_for_every_database
      with_database_yml(MULTIPLE) do |path|
        with_env(DATABASE_URL: "postgres://example/app", ANALYTICS_DATABASE_URL: nil) do
          error = assert_raises(KeyError) { database("production", path: path).configurations }

          assert_includes(error.message, "ANALYTICS_DATABASE_URL")
        end
      end
    end

    def test_activerecord_uses_the_primary_database
      assert_equal(Application.database.db_config, ActiveRecord::Base.connection_db_config)
      assert_equal(
        Application.database.names,
        ActiveRecord::Base.configurations.configs_for(env_name: "test").map(&:name)
      )
    end

    def test_needs_migration
      refute(Application.database.needs_migration?)
    end

    def test_available
      assert_predicate(Application.database, :available?)
    end

    def test_unavailable_when_a_database_does_not_answer
      pool = ActiveRecord::Base.connection_pool
      with_singleton_method(pool, :with_connection, -> (*) { raise ActiveRecord::ConnectionNotEstablished, "down" }) do
        refute_predicate(Application.database, :available?)
      end
    end

    private

    def database(name, path: Application.paths.config.join("database.yml"))
      Database.new(env: Environment.new(name: name), path: path)
    end

    def with_database_yml(content)
      in_tmpdir do |directory|
        path = directory.join("database.yml")
        path.write(content)
        yield(path)
      end
    end
  end
end

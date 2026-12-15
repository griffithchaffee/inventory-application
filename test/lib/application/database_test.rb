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
        assert_equal("db.internal", configurations.dig("development", "inventory", "host"))
        assert_equal("inventory_development", configurations.dig("development", "inventory", "database"))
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

    def test_file_paths_are_folder_then_identifier
      with_database_yml(MULTIPLE) do |path|
        database = database("development", path: path)

        assert_equal(Application.paths.db.join("migrate", "primary.rb"), database.file_path(:migration))
        assert_equal(Application.paths.db.join("seeds", "cache.rb"), database.file_path(:seed, :cache))
        assert_equal(Application.paths.db.join("schemas", "primary.rb"), database.schema_path)
        assert_equal(Application.paths.db.join("schemas", "cache.rb"), database.schema_path(:cache))
        assert_equal(Application.paths.db.join("migrate", "analytics.rb"), database.migration_file(:analytics).path)
      end
    end

    def test_file_path_rejects_unknown_kinds_and_identifiers
      error = assert_raises(KeyError) { Application.database.file_path(:fixture) }

      assert_includes(error.message, "[:migration, :schema, :seed]")
      assert_raises(KeyError) { Application.database.file_path(:schema, :missing) }
    end

    def test_database_url_applies_only_to_current_environment
      with_env(DATABASE_URL: "postgres://example/other") do
        configurations = database("development").configurations

        assert_equal("postgres://example/other", configurations.dig("development", "inventory", "url"))
        assert_nil(configurations.dig("test", "inventory", "url"))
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

    def test_schema_up_to_date
      assert_predicate(Application.database, :schema_up_to_date?)
    end

    def test_with_pool_keeps_the_open_test_transaction
      connection = ActiveRecord::Base.lease_connection

      Application.database.with_pool { |pool| assert_same(ActiveRecord::Base.connection_pool, pool) }

      assert_predicate(connection, :transaction_open?)
      assert_same(connection, ActiveRecord::Base.lease_connection)
    end

    def test_dump_schema_writes_the_header_and_schema
      in_tmpdir do |directory|
        path = Application.database.dump_schema!(path: directory.join("schemas", "inventory.rb"))

        assert_equal(directory.join("schemas", "inventory.rb"), path)
        assert_match(/\A# migration_sha1:.*\n# This file is auto-generated/, path.read)
        assert_includes(path.read, "ActiveRecord::Schema[")
      end
    end

    def test_schema_header_records_the_applied_migration
      digest = "a" * 40
      Application.database.migration_file.record!(ActiveRecord::Base.connection_pool, digest)
      in_tmpdir do |directory|
        path = Application.database.dump_schema!(path: directory.join("inventory.rb"))

        assert_equal("# migration_sha1: #{digest}\n", path.each_line.first)
      end
    end

    def test_migrate_and_rollback_run_the_migration_file_and_dump_the_schema
      database = Application.database
      in_tmpdir do |directory|
        migration = directory.join("inventory.rb")
        migration.write(
          MigrationFile.template("InventoryMigration")
            .sub("def change\n", "def change\n    create_table(:database_test_widgets)\n")
        )
        schema = directory.join("schema.rb")
        with_database_files(database, migration: migration, schema: schema) do
          assert_equal("pending", database.migration_status)
          assert(database.migrate!)
          assert_includes(schema.read, "database_test_widgets")
          assert_equal("applied", database.migration_status)
          refute(database.migrate!)

          assert(database.rollback!)
          refute_includes(schema.read, "database_test_widgets")
          assert_equal("pending", database.migration_status)
          refute(database.rollback!)
        end
      end
    end

    def test_load_schema_marks_the_recorded_migration_applied
      database = Application.database
      pool = ActiveRecord::Base.connection_pool
      in_tmpdir do |directory|
        migration = directory.join("inventory.rb")
        migration.write(MigrationFile.template("InventoryMigration"))
        schema = directory.join("schema.rb")
        with_database_files(database, migration: migration, schema: schema) do
          file = database.migration_file
          file.record!(pool, file.digest)
          database.dump_schema!
          file.record!(pool, "")
          database.load_schema!

          assert_equal("applied", database.migration_status)
          assert_predicate(database, :schema_up_to_date?)
        end
      end
    end

    def test_seed_loads_the_seed_file_when_present
      database = Application.database
      in_tmpdir do |directory|
        seeds = directory.join("inventory.rb")
        with_singleton_method(database, :file_path, -> (*) { seeds }) do
          refute(database.seed!)

          seeds.write("Application.config.database_test_seeded = true\n")
          assert(database.seed!)
        end
      end
      assert(Application.config.database_test_seeded)
    ensure
      Application.config.delete(:database_test_seeded)
    end

    def test_available
      assert_predicate(Application.database, :available?)
    end

    def test_unavailable_when_a_database_does_not_answer
      pool = ActiveRecord::Base.connection_pool
      with_singleton_method(pool, :with_connection, -> (*) { raise(ActiveRecord::ConnectionNotEstablished, "down") }) do
        refute_predicate(Application.database, :available?)
      end
    end

    # Points the database's migration file and schema at temporary files for the block.
    def with_database_files(database, migration:, schema:, &block)
      with_singleton_method(database, :migration_file, -> (*) { MigrationFile.new(path: migration) }) do
        with_singleton_method(database, :schema_path, -> (*) { schema }, &block)
      end
    end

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

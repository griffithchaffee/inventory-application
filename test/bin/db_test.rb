# frozen_string_literal: true

load(Application.root.join("bin", "db").to_s)

module Application
  class DatabaseCliTest < TestCase
    def test_splits_the_command_and_identifiers
      cli = DatabaseCli.new(argv: %w[migrate inventory analytics])

      assert_equal("migrate", cli.command)
      assert_equal(%w[inventory analytics], cli.identifiers)
    end

    def test_aborts_with_usage_without_an_identifier
      output = assert_aborts(%w[migrate])

      assert_includes(output, "usage: bin/db COMMAND IDENTIFIER...")
      assert_includes(output, "identifiers: inventory")
    end

    def test_aborts_with_usage_for_an_unknown_command_or_an_option
      assert_includes(assert_aborts(%w[explode inventory]), "usage:")
      assert_includes(assert_aborts(%w[migrate --all]), "usage:")
    end

    def test_aborts_listing_identifiers_for_an_unknown_database
      assert_includes(assert_aborts(%w[migrate nope]), "unknown database nope; expected one of inventory")
    end

    def test_usage_lists_every_command
      usage = DatabaseCli.new(argv: []).usage

      DatabaseCli::COMMANDS.each_key { |command| assert_includes(usage, "  #{command} ") }
    end

    def test_rollback_is_refused_in_test
      assert_includes(assert_aborts(%w[rollback inventory]), "rollback is not available in test")
    end

    def test_migrate_reports_whether_it_ran
      cli = DatabaseCli.new(argv: %w[migrate inventory])
      with_development do
        with_singleton_method(Application.database, :migrate!, -> (*) { true }) do
          assert_output("inventory: migrated, wrote db/schemas/inventory.rb\n") { cli.migrate("inventory") }
        end
        with_singleton_method(Application.database, :migrate!, -> (*) { false }) do
          assert_output("inventory: nothing to migrate\n") { cli.migrate("inventory") }
        end
      end
    end

    def test_migrate_in_test_loads_the_schema_only_when_it_changed
      cli = DatabaseCli.new(argv: %w[migrate inventory])
      loaded = []
      with_singleton_method(Application.database, :load_schema!, -> (name) { loaded << name }) do
        with_singleton_method(Application.database, :schema_up_to_date?, -> (*) { true }) do
          assert_output("") { cli.migrate("inventory") }
        end
        with_singleton_method(Application.database, :schema_up_to_date?, -> (*) { false }) do
          assert_output("inventory: loaded db/schemas/inventory.rb\n") { cli.migrate("inventory") }
        end
      end

      assert_equal(%w[inventory], loaded)
    end

    def test_rollback_reports_whether_it_ran_and_a_missing_file
      cli = DatabaseCli.new(argv: %w[rollback inventory])
      with_development do
        with_singleton_method(Application.database, :rollback!, -> (*) { true }) do
          assert_output("inventory: rolled back, wrote db/schemas/inventory.rb\n") { cli.rollback("inventory") }
        end
        with_singleton_method(Application.database, :rollback!, -> (*) { false }) do
          with_singleton_method(Application.database, :migration_status, -> (*) { "missing" }) do
            assert_output(/nothing to roll back: db\/migrate\/inventory.rb does not exist/) { cli.rollback("inventory") }
          end
          with_singleton_method(Application.database, :migration_status, -> (*) { "pending" }) do
            assert_output("inventory: nothing to roll back\n") { cli.rollback("inventory") }
          end
        end
      end
    end

    def test_status_prints_the_identifier_status_and_file
      cli = DatabaseCli.new(argv: %w[status inventory])
      with_singleton_method(Application.database, :migration_status, -> (*) { "applied" }) do
        assert_output(/\Ainventory +applied +db\/migrate\/inventory.rb\n\z/) { cli.status("inventory") }
      end
    end

    def test_drop_is_refused_in_production
      cli = DatabaseCli.new(argv: %w[drop inventory])
      with_singleton_method(Application, :env, -> { Environment.new(name: "production") }) do
        _output, error = capture_io { assert_raises(SystemExit) { cli.drop("inventory") } }

        assert_includes(error, "refusing to drop the production database")
      end
    end

    def test_new_migration_writes_the_template_unless_pending
      cli = DatabaseCli.new(argv: %w[new_migration inventory])
      in_tmpdir do |directory|
        path = directory.join("migrate", "inventory.rb")
        with_singleton_method(Application.database, :file_path, -> (*) { path }) do
          with_singleton_method(Application.database, :migration_status, -> (*) { "pending" }) do
            _output, error = capture_io { assert_raises(SystemExit) { cli.new_migration("inventory") } }

            assert_includes(error, "is pending; run `bin/db migrate inventory` first")
            refute_predicate(path, :exist?)
          end
          with_singleton_method(Application.database, :migration_status, -> (*) { "applied" }) do
            capture_io { cli.new_migration("inventory") }

            assert_equal(MigrationFile.template("InventoryMigration"), path.read)
          end
        end
      end
    end

    def test_prepare_creates_a_missing_database_then_migrates
      cli = DatabaseCli.new(argv: %w[prepare inventory])
      calls = []
      with_singleton_method(cli, :create, -> (name) { calls << [:create, name] }) do
        with_singleton_method(cli, :migrate, -> (name) { calls << [:migrate, name] }) do
          with_singleton_method(Application.database, :with_pool, -> (*) { raise(ActiveRecord::NoDatabaseError) }) do
            cli.prepare("inventory")
          end
          cli.prepare("inventory")
        end
      end

      assert_equal([[:create, "inventory"], [:migrate, "inventory"], [:migrate, "inventory"]], calls)
    end

    def test_reset_drops_creates_loads_and_seeds_outside_test
      cli = DatabaseCli.new(argv: %w[reset inventory])
      calls = []
      with_development do
        with_singleton_method(cli, :drop, -> (name) { calls << [:drop, name] }) do
          with_singleton_method(cli, :create, -> (name) { calls << [:create, name] }) do
            with_singleton_method(cli, :seed, -> (name) { calls << [:seed, name] }) do
              with_singleton_method(Application.database, :load_schema!, -> (name) { calls << [:load_schema, name] }) do
                cli.reset("inventory")
              end
            end
          end
        end
      end

      assert_equal(%i[drop create load_schema seed], calls.map(&:first))
    end

    # Runs the block as if APP_ENV were development (bin/db behaves differently in test).
    def with_development(&block)
      with_singleton_method(Application, :env, -> { Environment.new(name: "development") }, &block)
    end

    # Returns: what the CLI printed to stderr when it aborted
    def assert_aborts(argv)
      _output, error = capture_io do
        assert_raises(SystemExit) { DatabaseCli.new(argv: argv).call }
      end
      error
    end
  end
end

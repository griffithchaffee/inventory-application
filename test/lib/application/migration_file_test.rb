# frozen_string_literal: true

module Application
  class MigrationFileTest < TestCase
    MIGRATION = <<~RUBY
      # frozen_string_literal: true

      class InventoryMigration < ActiveRecord::Migration[8.1]
        def change
          create_table(:migration_file_widgets) { |t| t.string(:name) }
        end
      end
    RUBY

    def test_migration_class_is_loaded_without_a_global_constant
      with_migration(MIGRATION) do |file|
        klass = file.migration_class

        assert_operator(klass, :<, ActiveRecord::Migration)
        assert_equal("InventoryMigration", klass.name.demodulize)
        refute(Object.const_defined?(:InventoryMigration))
      end
    end

    def test_migration_class_needs_exactly_one_migration
      with_migration("class Nothing; end\n") do |file|
        error = assert_raises(ArgumentError) { file.migration_class }

        assert_includes(error.message, "defines 0 ActiveRecord::Migration subclasses; expected exactly 1")
      end
    end

    def test_up_runs_once_and_down_reverts
      with_migration(MIGRATION) do |file|
        assert_equal("pending", file.status(pool))
        assert(file.up!(pool))
        assert(connection.table_exists?(:migration_file_widgets))
        assert_equal("applied", file.status(pool))
        assert_equal(file.digest, file.applied_digest(pool))
        refute(file.up!(pool))

        assert(file.down!(pool))
        refute(connection.table_exists?(:migration_file_widgets))
        assert_equal("pending", file.status(pool))
        refute(file.down!(pool))
      end
    end

    def test_editing_an_applied_file_makes_it_pending
      with_migration(MIGRATION) do |file|
        file.up!(pool)
        file.path.write(MIGRATION.sub("migration_file_widgets", "migration_file_gadgets"))

        assert_equal("pending", file.status(pool))
      end
    end

    def test_missing_file
      file = MigrationFile.new(path: Pathname.new("/no/such/migration.rb"))

      assert_nil(file.digest)
      assert_equal("missing", file.status(pool))
      refute(file.up!(pool))
      refute(file.down!(pool))
    end

    def test_migration_without_ddl_transaction_runs_directly
      with_migration(MIGRATION.sub("  def change", "  disable_ddl_transaction!\n\n  def change")) do |file|
        file.up!(pool)

        assert(connection.table_exists?(:migration_file_widgets))
      end
    end

    def test_template_is_an_empty_migration
      template = MigrationFile.template("InventoryMigration")

      assert_includes(template, "< ActiveRecord::Migration[#{ActiveRecord::Migration.current_version}]")
      with_migration(template) do |file|
        assert_equal("InventoryMigration", file.migration_class.name.demodulize)
      end
    end

    def with_migration(content)
      in_tmpdir do |directory|
        path = directory.join("inventory.rb")
        path.write(content)
        yield(MigrationFile.new(path: path))
      end
    end

    def pool
      ActiveRecord::Base.connection_pool
    end

    def connection
      ActiveRecord::Base.lease_connection
    end
  end
end

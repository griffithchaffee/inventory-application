# frozen_string_literal: true

module Application
  # Runs db/example_migration.rb up and back down inside the test transaction, so every example
  # in it stays valid and reversible.
  class ExampleMigrationTest < TestCase
    def test_migrates_up
      migrate(:up)

      assert(connection.table_exists?(:example_items_tags))
      assert(connection.column_exists?(:example_items, :weight_kg))
      refute(connection.column_exists?(:example_items, :received_on))
      assert(connection.index_name_exists?(:example_items, "index_example_items_on_location_name"))
      assert(connection.column_exists?(:example_locations, :notes))
      refute(connection.table_exists?(:example_scratchpad))
      assert_equal(1, connection.select_value("SELECT count(*) FROM example_locations"))
    end

    def test_rolls_back_completely
      tables = connection.tables
      migrate(:up)
      migrate(:down)

      assert_equal(tables.sort, connection.tables.sort)
    end

    def migrate(direction)
      klass = MigrationFile.new(path: Application.paths.db.join("example_migration.rb")).migration_class
      klass.new.migrate(direction)
    end

    def connection
      ActiveRecord::Base.lease_connection
    end
  end
end

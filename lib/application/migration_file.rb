# frozen_string_literal: true

require("digest")

module Application
  # The single current migration of one database: db/migrate/<identifier>.rb, holding one
  # ActiveRecord::Migration subclass. Migrations are not kept as history: once a migration is
  # applied (and the schema dumped), the file is replaced by the next one.
  #
  # The SHA1 of the applied file is stored in the database's ar_internal_metadata
  # (METADATA_KEY), so an unchanged file is not run twice and an edited one is pending again.
  class MigrationFile
    METADATA_KEY = "migration_sha1"
    STATUSES = %w[missing applied pending].freeze

    attr_accessor(:path)

    # path: Pathname of the migration file (it may not exist yet)
    def initialize(path:)
      self.path = path
    end

    # Returns: the file's SHA1 hex digest, or nil when the file does not exist
    def digest
      Digest::SHA1.hexdigest(path.read) if path.file?
    end

    # The migration class the file defines. The file is evaluated inside an anonymous module, so
    # loading it again (or loading another database's file) never redefines a global constant.
    #
    #   migration_class  # => #<Module:0x...>::InventoryMigration
    #   migration_class  # ArgumentError: Application::MigrationFile: db/migrate/inventory.rb defines 0
    #                    #   ActiveRecord::Migration subclasses; expected exactly 1
    #
    # Returns: a subclass of ActiveRecord::Migration
    def migration_class
      namespace = Module.new
      namespace.module_eval(path.read, path.to_s)
      classes = namespace.constants.map { |name| namespace.const_get(name) }
      classes = classes.select { |value| value.is_a?(Class) && value < ActiveRecord::Migration }
      return classes.first if classes.size == 1

      raise(
        ArgumentError,
        "#{self.class}: #{path} defines #{classes.size} ActiveRecord::Migration subclasses; expected exactly 1"
      )
    end

    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    # Returns: one of STATUSES ("missing" when there is no file)
    def status(pool)
      return "missing" unless path.file?

      applied?(pool) ? "applied" : "pending"
    end

    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    def applied?(pool)
      digest.present? && applied_digest(pool) == digest
    end

    # Runs the migration's `up` (or `change`) when it is pending and records it as applied.
    #
    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    # Returns: true when it ran, false when the file is missing or already applied
    def up!(pool)
      return false if !path.file? || applied?(pool)

      run(pool, :up)
      record!(pool, digest)
      true
    end

    # Reverts the applied migration (`down`, or `change` reversed) and records it as pending.
    #
    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    # Returns: true when it ran, false when the file is missing or not applied
    def down!(pool)
      return false unless applied?(pool)

      run(pool, :down)
      record!(pool, "")
      true
    end

    # Stores digest as the applied migration (an empty String: none applied).
    #
    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    def record!(pool, digest)
      metadata = pool.internal_metadata
      metadata.create_table
      metadata[METADATA_KEY] = digest
    end

    # pool: ActiveRecord::ConnectionAdapters::ConnectionPool of the database
    # Returns: the stored SHA1, or nil when none is recorded
    def applied_digest(pool)
      metadata = pool.internal_metadata
      metadata[METADATA_KEY].presence if metadata.table_exists?
    end

    # Runs the migration in one transaction unless it calls disable_ddl_transaction!.
    #
    # direction: :up or :down
    def run(pool, direction)
      klass = migration_class
      migration = klass.new(klass.name.demodulize)
      return migration.migrate(direction) if klass.disable_ddl_transaction

      pool.with_connection { |connection| connection.transaction(requires_new: true) { migration.migrate(direction) } }
    end

    # The Ruby written by `bin/db new_migration`.
    #
    #   template("InventoryMigration")  # => "# frozen_string_literal: true\n\n# The current migration..."
    #
    # class_name: the migration class's name
    def self.template(class_name)
      <<~RUBY
        # frozen_string_literal: true

        # The current migration of this database. Run with `bin/db migrate`, undo with
        # `bin/db rollback`. Once applied and deployed it is replaced by the next migration
        # (`bin/db new_migration`); db/example_migration.rb shows every basic operation.
        class #{class_name} < ActiveRecord::Migration[#{ActiveRecord::Migration.current_version}]
          def change
          end
        end
      RUBY
    end
  end
end

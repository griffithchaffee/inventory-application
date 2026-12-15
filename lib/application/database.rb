# frozen_string_literal: true

require("digest")
require("erb")
require("yaml")

module Application
  # Reads config/database.yml (ERB + YAML) and connects ActiveRecord.
  #
  # Each environment holds one or more databases keyed by identifier (Rails'
  # three-tier format; a flat environment block is treated as a single
  # "primary" database). The identifier names the database without its
  # environment: `inventory` is inventory_development, inventory_test, ...
  # The first database of an environment is the primary one, which
  # ActiveRecord::Base connects to. Other databases are reached through an
  # abstract model class that calls
  #   connects_to(database: {writing: Application.database.db_config(:analytics)})
  #
  # Per database (current environment only):
  # - DATABASE_URL (primary) or <IDENTIFIER>_DATABASE_URL (others) overrides
  #   the file's settings; production requires it.
  # - its files are db/<folder>/<identifier>.rb (FOLDERS): the one current
  #   migration (see MigrationFile), the schema dump and the seeds.
  class Database
    PRIMARY = "primary"
    FOLDERS = {migration: "migrate", schema: "schemas", seed: "seeds"}.freeze
    # First line of every schema dump: the SHA1 of the migration file the schema includes.
    SCHEMA_HEADER = "# #{MigrationFile::METADATA_KEY}: "

    attr_accessor(:env, :path)

    # path: config/database.yml
    def initialize(env:, path:)
      self.env = env
      self.path = path
    end

    # Every environment of the file, each normalized to databases keyed by identifier (with
    # url, from DATABASE_URL/<IDENTIFIER>_DATABASE_URL, for the current environment). The
    # `default` key is dropped.
    #
    #   configurations
    #   # => {"development" => {"inventory" => {"adapter" => "postgresql", "database" => "inventory_development"}},
    #   #     "test" => {...}, "production" => {...}}
    def configurations
      @configurations ||= begin
        all = YAML.safe_load(ERB.new(File.read(path.to_s)).result, aliases: true)
        all.except("default").to_h do |env_name, block|
          databases = block.values.all?(Hash) ? block : {PRIMARY => block}
          [env_name, databases.to_h { |name, config| [name, complete(env_name, name, databases.keys.first, config)] }]
        end
      end
    end

    # Database identifiers of the current environment, primary first.
    def names
      environment_configurations.keys
    end

    def primary_name
      names.first
    end

    # The settings Hash of one database; KeyError naming the known databases otherwise.
    #
    #   configuration              # => {"adapter" => "postgresql", "database" => "inventory_development", ...}
    #   configuration(:analytics)  # KeyError: ... has no "analytics" database for "development" (found: ["inventory"])
    #
    # name: a database identifier of the current environment
    def configuration(name = primary_name)
      environment_configurations.fetch(name.to_s) do
        raise(
          KeyError,
          "#{self.class}: #{path} has no #{name.to_s.inspect} database for #{env.to_s.inspect} (found: #{names.inspect})"
        )
      end
    end

    # ActiveRecord::DatabaseConfigurations::HashConfig for one database of the
    # current environment. Pass it (never a symbol) to connects_to:
    #
    #   connects_to(database: {writing: Application.database.db_config(:analytics)})
    #
    # name: a database identifier of the current environment
    # Returns: ActiveRecord::DatabaseConfigurations::HashConfig
    def db_config(name = primary_name)
      configuration(name)
      database_configurations.configs_for(env_name: env.to_s, name: name.to_s, include_hidden: true)
    end

    # Hands every environment to ActiveRecord. Runs before app/ is eager loaded
    # (lib/gems/active_record.rb) so models can call connects_to.
    def configure!
      ActiveRecord::Base.configurations = configurations
      ActiveRecord::Base.logger = Application.logger
    end

    def connect!
      ActiveRecord::Base.establish_connection(db_config)
    end

    # The file of one kind for one database: every bin/db command finds its file this way.
    #
    #   file_path(:migration, :inventory)  # => #<Pathname .../db/migrate/inventory.rb>
    #   file_path(:schema, :inventory)     # => #<Pathname .../db/schemas/inventory.rb>
    #   file_path(:seed)                   # => #<Pathname .../db/seeds/inventory.rb> (primary)
    #   file_path(:fixture, :inventory)    # KeyError: Application::Database: unknown file kind :fixture; expected ...
    #   file_path(:schema, :missing)       # KeyError: ... has no "missing" database for "development" ...
    #
    # kind: a key of FOLDERS
    # name: a database identifier of the current environment
    # Returns: a Pathname (the file may not exist)
    def file_path(kind, name = primary_name)
      folder = FOLDERS.fetch(kind) do
        raise(KeyError, "#{self.class}: unknown file kind #{kind.inspect}; expected one of #{FOLDERS.keys.inspect}")
      end
      configuration(name)
      Application.paths.db.join(folder, "#{name}.rb")
    end

    # name: a database identifier of the current environment
    # Returns: db/schemas/<name>.rb
    def schema_path(name = primary_name)
      file_path(:schema, name)
    end

    # name: a database identifier of the current environment
    # Returns: MigrationFile for db/migrate/<name>.rb
    def migration_file(name = primary_name)
      MigrationFile.new(path: file_path(:migration, name))
    end

    # Runs the database's migration file when it is pending, then dumps the schema.
    #
    # name: a database identifier of the current environment
    # Returns: true when the migration ran
    def migrate!(name = primary_name)
      ran = with_pool(name) { |pool| migration_file(name).up!(pool) }
      dump_schema!(name) if ran
      ran
    end

    # Reverts the database's applied migration file, then dumps the schema.
    #
    # name: a database identifier of the current environment
    # Returns: true when the migration was reverted
    def rollback!(name = primary_name)
      ran = with_pool(name) { |pool| migration_file(name).down!(pool) }
      dump_schema!(name) if ran
      ran
    end

    # name: a database identifier of the current environment
    # Returns: one of MigrationFile::STATUSES
    def migration_status(name = primary_name)
      with_pool(name) { |pool| migration_file(name).status(pool) }
    end

    # Loads db/seeds/<name>.rb when it exists.
    #
    # name: a database identifier of the current environment
    # Returns: true when a seed file was loaded
    def seed!(name = primary_name)
      path = file_path(:seed, name)
      return false unless path.file?

      load(path.to_s)
      true
    end

    # Points ActiveRecord::Tasks::DatabaseTasks (used by bin/db and the test
    # helper) at this app instead of Rails.
    #
    # Returns: ActiveRecord::Tasks::DatabaseTasks
    def configure_tasks!
      tasks = ActiveRecord::Tasks::DatabaseTasks
      tasks.env = env.to_s
      tasks.root = Application.root.to_s
      tasks.db_dir = Application.paths.db.to_s
      tasks.database_configuration = configurations
      tasks
    end

    # Yields the pool of one database. When ActiveRecord::Base already uses that database its
    # own pool is yielded, so an open transaction (a test's) is kept; otherwise ActiveRecord::Base
    # points at the database for the block and then back at the primary (a temporary pool, which
    # replaces the current one). For bin/db and test setup only.
    #
    #   with_pool(:analytics) { |pool| migration_file(:analytics).status(pool) }
    #
    # name: a database identifier of the current environment
    # block: pool is an ActiveRecord::ConnectionAdapters::ConnectionPool
    # Returns: the block's value
    def with_pool(name = primary_name, &block)
      config = db_config(name)
      # The established pool (not `connected?`: connections open lazily, on the first query).
      current = ActiveRecord::Base.connection_handler.retrieve_connection_pool(
        ActiveRecord::Base.connection_specification_name
      )&.db_config
      if current && current.env_name == config.env_name && current.name == config.name
        return yield(ActiveRecord::Base.connection_pool)
      end

      configure_tasks!.with_temporary_pool_for_each(env: env.to_s, name: config.name, &block)
    end

    # Loads db/schemas/<name>.rb (replacing the tables it defines) and marks the migration whose
    # SHA1 its header records as applied, so `bin/db migrate` does not run it again.
    #
    # name: a database identifier of the current environment
    def load_schema!(name = primary_name)
      path = schema_path(name)
      with_pool(name) do |pool|
        configure_tasks!.load_schema(db_config(name), :ruby, path.to_s)
        header = path.each_line.first.to_s
        digest = header.start_with?(SCHEMA_HEADER) ? header.delete_prefix(SCHEMA_HEADER).strip : ""
        migration_file(name).record!(pool, digest)
      end
    end

    # Writes the database's current schema as Ruby (ActiveRecord::Schema). Its first line records
    # the applied migration's SHA1 (SCHEMA_HEADER, empty when none), for load_schema!. Writing
    # schema_path(name) also records the file as loaded, so schema_up_to_date? stays true.
    #
    #   dump_schema!(:inventory)                         # => #<Pathname .../db/schemas/inventory.rb>
    #   dump_schema!(:inventory, path: tmp.join("a.rb"))  # => #<Pathname .../a.rb>
    #
    # name: a database identifier of the current environment
    # path: file to write (default schema_path(name)); its directory is created if missing
    # Returns: path
    def dump_schema!(name = primary_name, path: schema_path(name))
      path.dirname.mkpath
      with_pool(name) do |pool|
        path.open("w:utf-8") do |file|
          file.puts("#{SCHEMA_HEADER}#{migration_file(name).applied_digest(pool)}".strip)
          ActiveRecord::SchemaDumper.dump(pool, file)
        end
        if path == schema_path(name)
          pool.internal_metadata.create_table_and_set_flags(env.to_s, Digest::SHA1.hexdigest(path.read))
        end
      end
      path
    end

    # False when db/schemas/<name>.rb changed since it was last loaded into (or dumped from) the
    # database.
    #
    # name: a database identifier of the current environment
    def schema_up_to_date?(name = primary_name)
      path = schema_path(name)
      with_pool(name) do |pool|
        metadata = pool.internal_metadata
        metadata.table_exists? && metadata[:schema_sha1] == Digest::SHA1.hexdigest(path.read)
      end
    end

    # True when every connected database answers `SELECT 1`; logs and returns false otherwise.
    def available?
      ActiveRecord::Base.connection_handler.connection_pool_list(:all).all? do |pool|
        pool.with_connection { |connection| connection.select_value("SELECT 1") == 1 }
      end
    rescue ActiveRecord::ActiveRecordError, PG::Error => error
      Application.logger.warn("database unavailable: #{error.class}: #{error.message}")
      false
    end

    def environment_configurations
      configurations.fetch(env.to_s) do
        raise(
          KeyError,
          "#{self.class}: #{path} has no #{env.to_s.inspect} block (found: #{configurations.keys.inspect})"
        )
      end
    end

    # env_name: the environment the config belongs to; only the current one gets a url
    # name: the database name within that environment
    # primary: name of the environment's primary database
    # config: the database's settings Hash from the file
    # Returns: config with url added when set
    def complete(env_name, name, primary, config)
      url = (env_name == env.to_s) ? database_url(name, primary) : nil
      url ? config.merge("url" => url) : config
    end

    # Returns: ActiveRecord::DatabaseConfigurations
    def database_configurations
      @database_configurations ||= ActiveRecord::DatabaseConfigurations.new(configurations)
    end

    # Returns: the URL from DATABASE_URL (primary) or <IDENTIFIER>_DATABASE_URL, or nil when unset or blank.
    def database_url(name, primary)
      variable = (name == primary) ? "DATABASE_URL" : "#{name.upcase}_DATABASE_URL"
      # DATABASE_URL is read literally so test/env_example_test.rb sees it.
      url = (name == primary) ? ENV["DATABASE_URL"] : ENV[variable]
      raise(KeyError, "#{self.class}: #{variable} is required in production") if env.production? && url.blank?

      url.presence
    end
  end
end

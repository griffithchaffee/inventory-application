# frozen_string_literal: true

require("erb")
require("yaml")

module Application
  # Reads config/database.yml (ERB + YAML) and connects ActiveRecord.
  #
  # Each environment holds one or more named databases (Rails' three-tier
  # format); a flat environment block is treated as a single "primary"
  # database. The first database of an environment is the primary one, which
  # ActiveRecord::Base connects to. Other databases are reached through an
  # abstract model class that calls
  #   connects_to(database: {writing: Application.database.db_config(:analytics)})
  #
  # Per database (current environment only):
  # - DATABASE_URL (primary) or <NAME>_DATABASE_URL (others) overrides the
  #   file's settings; production requires it.
  # - migrations live in db/migrate (primary) or db/<name>_migrate, unless the
  #   block sets migrations_paths.
  # - the schema is dumped to db/schema.rb (primary) or db/<name>_schema.rb.
  class Database
    # @rbs @configurations: Hash[String, Hash[String, Hash[String, untyped]]]?
    # @rbs @database_configurations: untyped -- ActiveRecord::DatabaseConfigurations

    PRIMARY = "primary"

    attr_accessor(:env) #: Environment
    attr_accessor(:path) #: Pathname

    # @rbs env: Environment
    # @rbs path: Pathname -- config/database.yml
    # @rbs return: void
    def initialize(env:, path:)
      self.env = env
      self.path = path
    end

    # Every environment of the file, each normalized to named databases with their
    # migrations_paths filled in (and url, from DATABASE_URL/<NAME>_DATABASE_URL, for the
    # current environment). The `default` key is dropped.
    #
    #   configurations
    #   # => {"development" => {"primary" => {"adapter" => "postgresql", "database" => "inventory_development",
    #   #                                    "migrations_paths" => ".../db/migrate"}},
    #   #     "test" => {...}, "production" => {...}}
    #
    # @rbs return: Hash[String, Hash[String, Hash[String, untyped]]]
    def configurations
      @configurations ||= begin
        all = YAML.safe_load(ERB.new(File.read(path.to_s)).result, aliases: true)
        all.except("default").to_h do |env_name, block|
          databases = block.values.all?(Hash) ? block : {PRIMARY => block}
          [env_name, databases.to_h { |name, config| [name, complete(env_name, name, databases.keys.first, config)] }]
        end
      end
    end

    # Database names of the current environment, primary first.
    #
    # @rbs return: Array[String]
    def names
      environment_configurations.keys
    end

    # @rbs return: String
    def primary_name
      names.first
    end

    # The settings Hash of one database; KeyError naming the known databases otherwise.
    #
    #   configuration              # => {"adapter" => "postgresql", "database" => "inventory_development", ...}
    #   configuration(:analytics)  # KeyError: ... has no "analytics" database for "development" (found: ["primary"])
    #
    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: Hash[String, untyped]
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
    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: untyped -- ActiveRecord::DatabaseConfigurations::HashConfig
    def db_config(name = primary_name)
      configuration(name)
      database_configurations.configs_for(env_name: env.to_s, name: name.to_s, include_hidden: true)
    end

    # Hands every environment to ActiveRecord. Runs before app/ is eager loaded
    # (lib/gems/active_record.rb) so models can call connects_to.
    #
    # @rbs return: void
    def configure!
      ActiveRecord::Base.configurations = configurations
      ActiveRecord::Base.logger = Application.logger
    end

    # @rbs return: void
    def connect!
      ActiveRecord::Base.establish_connection(db_config)
    end

    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: Pathname
    def migrations_path(name = primary_name)
      Pathname.new(Array(db_config(name).migrations_paths).fetch(0))
    end

    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: Pathname -- db/schema.rb (primary) or db/<name>_schema.rb
    def schema_path(name = primary_name)
      Application.paths.db.join(db_config(name).schema_dump)
    end

    # Points ActiveRecord::Tasks::DatabaseTasks (used by bin/db and the test
    # helper) at this app instead of Rails.
    #
    # @rbs return: untyped -- ActiveRecord::Tasks::DatabaseTasks
    def configure_tasks!
      tasks = ActiveRecord::Tasks::DatabaseTasks
      tasks.env = env.to_s
      tasks.root = Application.root.to_s
      tasks.db_dir = Application.paths.db.to_s
      tasks.migrations_paths = [migrations_path.to_s]
      tasks.database_configuration = configurations
      ActiveRecord::Migrator.migrations_paths = tasks.migrations_paths
      tasks
    end

    # Points ActiveRecord::Base at one database for the block (yielding its
    # pool), then back at the primary. For bin/db and test setup only.
    #
    #   with_pool(:analytics) { |pool| pool.migration_context.needs_migration? }
    #
    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs &block: (untyped pool) -> untyped -- pool is an ActiveRecord::ConnectionAdapters::ConnectionPool
    # @rbs return: untyped -- the block's value
    def with_pool(name = primary_name, &block)
      configure_tasks!.with_temporary_pool_for_each(env: env.to_s, name: db_config(name).name, &block)
    end

    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: void
    def load_schema!(name = primary_name)
      with_pool(name) { configure_tasks!.load_schema(db_config(name), :ruby, schema_path(name).to_s) }
    end

    # @rbs name: String | Symbol -- a database name of the current environment
    # @rbs return: bool
    def needs_migration?(name = primary_name)
      with_pool(name) { |pool| pool.migration_context.needs_migration? }
    end

    # True when every connected database answers `SELECT 1`; logs and returns false otherwise.
    #
    # @rbs return: bool
    def available?
      ActiveRecord::Base.connection_handler.connection_pool_list(:all).all? do |pool|
        pool.with_connection { |connection| connection.select_value("SELECT 1") == 1 }
      end
    rescue ActiveRecord::ActiveRecordError, PG::Error => error
      Application.logger.warn("database unavailable: #{error.class}: #{error.message}")
      false
    end

    # @rbs return: Hash[String, Hash[String, untyped]]
    def environment_configurations
      configurations.fetch(env.to_s) do
        raise(
          KeyError,
          "#{self.class}: #{path} has no #{env.to_s.inspect} block (found: #{configurations.keys.inspect})"
        )
      end
    end

    # @rbs env_name: String
    # @rbs name: String
    # @rbs primary: String -- name of the environment's primary database
    # @rbs config: Hash[String, untyped]
    # @rbs return: Hash[String, untyped]
    def complete(env_name, name, primary, config)
      config = config.merge("migrations_paths" => default_migrations_path(name, primary)) { |_key, own| own }
      url = (env_name == env.to_s) ? database_url(name, primary) : nil
      url ? config.merge("url" => url) : config
    end

    # @rbs name: String
    # @rbs primary: String
    # @rbs return: String
    def default_migrations_path(name, primary)
      Application.paths.db.join((name == primary) ? "migrate" : "#{name}_migrate").to_s
    end

    # @rbs return: untyped -- ActiveRecord::DatabaseConfigurations
    def database_configurations
      @database_configurations ||= ActiveRecord::DatabaseConfigurations.new(configurations)
    end

    # @rbs name: String
    # @rbs primary: String
    # @rbs return: String?
    def database_url(name, primary)
      variable = (name == primary) ? "DATABASE_URL" : "#{name.upcase}_DATABASE_URL"
      url = (name == primary) ? ENV["DATABASE_URL"] : ENV["#{name.upcase}_DATABASE_URL"]
      raise(KeyError, "#{self.class}: #{variable} is required in production") if env.production? && url.blank?

      url.presence
    end
  end
end

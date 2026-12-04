# frozen_string_literal: true

require("erb")
require("yaml")

module Application
  # Reads config/database.yml (ERB + YAML) and connects ActiveRecord.
  # DATABASE_URL, when set, takes precedence over the file's settings.
  # Production requires DATABASE_URL.
  class Database
    attr_reader(:env, :path)

    def initialize(env:, path:)
      self.env = env
      self.path = path
    end

    def configurations
      @configurations ||= begin
        all = YAML.safe_load(ERB.new(File.read(path.to_s)).result, aliases: true)
        all.except("default").to_h do |name, config|
          url = (name == env.to_s) ? database_url : nil
          [name, url ? config.merge("url" => url) : config]
        end
      end
    end

    def configuration
      configurations.fetch(env.to_s) do
        raise(
          KeyError,
          "#{self.class}: #{path} has no #{env.to_s.inspect} block (found: #{configurations.keys.inspect})"
        )
      end
    end

    def connect!
      ActiveRecord::Base.configurations = configurations
      ActiveRecord::Base.logger = Application.logger
      ActiveRecord::Base.establish_connection(env.to_sym)
    end

    def migrations_path
      Application.paths.db.join("migrate")
    end

    def schema_path
      Application.paths.db.join("schema.rb")
    end

    # Points ActiveRecord::Tasks::DatabaseTasks (used by bin/db and the test
    # helper) at this app instead of Rails.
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

    def db_config
      ActiveRecord::Base.configurations.configs_for(env_name: env.to_s, name: "primary")
    end

    def load_schema!
      configure_tasks!.load_schema(db_config, :ruby, schema_path.to_s)
      ActiveRecord::Base.establish_connection(env.to_sym)
    end

    def needs_migration?
      ActiveRecord::Base.connection_pool.migration_context.needs_migration?
    end

    # True when the database answers `SELECT 1`.
    def available?
      ActiveRecord::Base.connection_pool.with_connection { |connection| connection.select_value("SELECT 1") == 1 }
    rescue ActiveRecord::ActiveRecordError, PG::Error => error
      Application.logger.warn("database unavailable: #{error.class}: #{error.message}")
      false
    end

    private

    attr_writer(:env, :path)

    def database_url
      env.production? ? ENV.fetch("DATABASE_URL") : ENV["DATABASE_URL"].presence
    end
  end
end

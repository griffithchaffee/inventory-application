# frozen_string_literal: true

require("logger")
require("pathname")
require("securerandom")

require_relative("application/version")
require_relative("application/environment")
require_relative("application/path")
require_relative("application/migration_file")
require_relative("application/database")

# Root namespace for every app constant. Holds process-wide state behind
# accessors; there are no global variables.
module Application
  module Controllers
  end

  module Actions
  end

  module Models
  end

  module Queries
  end

  module Services
  end

  NAME = "inventory"

  ZEITWERK_LAYERS = %w[controllers actions models queries services].freeze

  # Returns: the project root (the directory holding lib/)
  def self.root
    @root ||= Pathname.new(File.expand_path("..", __dir__))
  end

  # Returns: an Environment from APP_ENV (default development)
  def self.env
    @env ||= Environment.new(name: ENV.fetch("APP_ENV", "development"))
  end

  # Settings filled by config/application.rb; read as `Application.config.some_key`.
  #
  # Returns: ActiveSupport::OrderedOptions
  def self.config
    @config ||= ActiveSupport::OrderedOptions.new
  end

  # Named directories: every top-level project directory in `only`, plus each directory under app/.
  #
  #   Application.paths.config.join("database.yml")  # => Pathname .../config/database.yml
  #   Application.paths.routes                       # => Path for app/routes
  def self.paths
    @paths ||= Path.new(root: root, only: %w[app lib config db]).tap do |paths|
      paths.app.root.children.select(&:directory?).each do |child|
        paths.tree[child.basename.to_s] = paths.app.send(child.basename.to_s)
      end
    end
  end

  # Returns: a Logger to $stdout at APP_LOG_LEVEL (default info); discards output in test
  def self.logger
    @logger ||= Logger.new(
      env.test? ? File::NULL : $stdout,
      level: ENV.fetch("APP_LOG_LEVEL", "info"),
      progname: NAME
    )
  end

  # Returns: a Version read from config/version.yml
  def self.version
    @version ||= Version.new(path: paths.config.join("version.yml"))
  end

  # Returns: a Database for config/database.yml and the current environment
  def self.database
    @database ||= Database.new(env: env, path: paths.config.join("database.yml"))
  end

  # Returns: Zeitwerk::Loader for app/<layer>/ (configured by lib/gems/zeitwerk.rb)
  def self.loader
    @loader ||= Zeitwerk::Loader.new
  end

  # The boot sequence (docs/architecture.md). Idempotent.
  def self.boot!
    return self if booted?

    require_relative("gems/active_support")
    require_sorted(paths.lib.join("ruby"))
    require_sorted(paths.lib.join("roda", "plugins"))
    require(paths.lib.join("gems", "setup").to_s)

    require(paths.config.join("application").to_s)

    database.connect!
    require(paths.lib.join("roda", "router").to_s)

    require_sorted(paths.routes)
    @booted = true
    self
  end

  def self.booted?
    @booted == true
  end

  # Highest precedence first; dotenv never overwrites a variable that is
  # already set, so real ENV beats every file. The files live in config/.
  # .env.local is skipped in test so a developer's overrides cannot change
  # test results.
  #
  #   Application.dotenv_files  # APP_ENV=development
  #   # => [".../config/.env.development.local", ".../config/.env.development",
  #   #     ".../config/.env.local", ".../config/.env"]
  #
  # Returns: absolute path Strings, highest precedence first
  def self.dotenv_files
    files = []
    files << ".env.#{env}.local"
    files << ".env.#{env}"
    files << ".env.local" unless env.test?
    files << ".env"
    files.map { |file| paths.config.join(file).to_s }
  end

  def self.require_sorted(directory)
    Dir.glob(directory.join("**", "*.rb").to_s).sort.each { |file| require(file) }
  end
end

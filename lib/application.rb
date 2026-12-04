# frozen_string_literal: true

require("logger")
require("pathname")
require("securerandom")

require_relative("application/version")
require_relative("application/environment")
require_relative("application/paths")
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

  ACTIVE_SUPPORT_EXTENSIONS = %w[
    active_support
    active_support/concern
    active_support/ordered_options
    active_support/core_ext/module/delegation
    active_support/core_ext/object/blank
    active_support/core_ext/string/inflections
    active_support/core_ext/string/output_safety
  ]
    .freeze

  ZEITWERK_LAYERS = %w[controllers actions models queries services].freeze

  class << self
    def root
      @root ||= Pathname.new(File.expand_path("..", __dir__))
    end

    def env
      @env ||= Environment.new(name: ENV.fetch("APP_ENV", "development"))
    end

    def config
      @config ||= ActiveSupport::OrderedOptions.new
    end

    def paths
      @paths ||= Paths.new(root: root)
    end

    def logger
      @logger ||= Logger.new(
        env.test? ? File::NULL : $stdout,
        level: ENV.fetch("LOG_LEVEL", "info"),
        progname: NAME
      )
    end

    def version
      @version ||= Version.new(path: paths.config.join("version.yml"))
    end

    def database
      @database ||= Database.new(env: env, path: paths.config.join("database.yml"))
    end

    def loader
      @loader ||= Zeitwerk::Loader.new
    end

    def booted?
      @booted == true
    end

    # The boot sequence (docs/architecture.md). Idempotent.
    def boot!
      return self if booted?

      load_dotenv
      require_sorted(paths.lib.join("ruby"))
      require_sorted(paths.lib.join("roda", "plugins"))
      ACTIVE_SUPPORT_EXTENSIONS.each { |feature| require(feature) }
      require("active_record")

      configure
      database.connect!
      setup_loader
      require(paths.app.join("router").to_s)

      require_sorted(paths.routes)
      booted!
    end

    def booted!
      @booted = true
      self
    end

    # Highest precedence first; dotenv never overwrites a variable that is
    # already set, so real ENV beats every file. .env.local is skipped in test
    # so a developer's overrides cannot change test results.
    def dotenv_files
      files = [".env.#{env}.local"]
      files << ".env.local" unless env.test?
      files.push(".env.#{env}", ".env")
      files.map { |file| root.join(file).to_s }
    end

    private

    def load_dotenv
      return if env.production?

      Dotenv.load(*dotenv_files)
    end

    def configure
      config.cache_templates = !env.development?
      config.cache_views = env.production? || ENV.fetch("CACHE_VIEWS", "0") == "1"
      config.session_secret = env.production? ? ENV.fetch("SESSION_SECRET") : ENV.fetch("SESSION_SECRET") {
        SecureRandom.hex(64)
      }
      config.show_backtraces = env.development?
    end

    def setup_loader
      ZEITWERK_LAYERS.each do |layer|
        loader.push_dir(paths.app.join(layer), namespace: const_get(layer.camelize))
      end

      loader.enable_reloading if env.development?
      loader.setup
      loader.eager_load if env.production? || env.test?
    end

    def require_sorted(directory)
      Dir.glob(directory.join("**", "*.rb").to_s).sort.each { |file| require(file) }
    end
  end
end

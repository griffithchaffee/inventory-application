# frozen_string_literal: true

require("logger")
require("pathname")
require("securerandom")

require_relative("application/version")
require_relative("application/environment")
require_relative("application/path")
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
      @paths ||= Path.new(root: root, only: %w[app lib config db]).tap do |paths|
        paths.app.root.children.select(&:directory?).each do |child|
          paths.tree[child.basename.to_s] = paths.app.send(child.basename.to_s)
        end
      end
    end

    def logger
      @logger ||= Logger.new(
        env.test? ? File::NULL : $stdout,
        level: ENV.fetch("APP_LOG_LEVEL", "info"),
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

      require_relative("gems/active_support")
      require_sorted(paths.lib.join("ruby"))
      require_sorted(paths.lib.join("roda", "plugins"))
      require(paths.lib.join("gems", "setup").to_s)

      configure
      database.connect!
      require(paths.app.join("router").to_s)

      require_sorted(paths.routes)
      booted!
    end

    def booted!
      @booted = true
      self
    end

    # Highest precedence first; dotenv never overwrites a variable that is
    # already set, so real ENV beats every file. The files live in config/.
    # .env.local is skipped in test so a developer's overrides cannot change
    # test results.
    def dotenv_files
      files = []
      files << ".env.#{env}.local"
      files << ".env.#{env}"
      files << ".env.local" unless env.test?
      files << ".env"
      files.map { |file| paths.config.join(file).to_s }
    end

    private

    def configure
      config.cache_templates = !env.development?
      config.cache_views = env.production? || ENV.fetch("APP_CACHE_VIEWS", "0") == "1"
      config.session_secret = env.production? ? ENV.fetch("APP_SESSION_SECRET") : ENV.fetch("APP_SESSION_SECRET") {
        SecureRandom.hex(64)
      }
      config.show_backtraces = env.development?
    end

    def require_sorted(directory)
      Dir.glob(directory.join("**", "*.rb").to_s).sort.each { |file| require(file) }
    end
  end
end

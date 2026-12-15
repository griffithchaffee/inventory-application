# frozen_string_literal: true

# Fills Application.config (an ActiveSupport::OrderedOptions). Required by
# Application.boot! after gem setup, so dotenv values are already in ENV.
Application.config.tap do |config|
  env = Application.env

  config.cache_templates = !env.development?
  config.cache_views = env.production? || ENV.fetch("APP_CACHE_VIEWS", "0") == "1"
  config.session_secret = env.production? ? ENV.fetch("APP_SESSION_SECRET") : ENV.fetch("APP_SESSION_SECRET") {
    SecureRandom.hex(64)
  }
  config.show_backtraces = env.development?
  # Organizations are served from <subdomain>.<domain>; the bare domain has no organization.
  config.domain = env.production? ? ENV.fetch("APP_DOMAIN") : ENV.fetch("APP_DOMAIN", "localhost")
end

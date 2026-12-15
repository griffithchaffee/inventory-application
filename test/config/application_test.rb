# frozen_string_literal: true

module Application
  # config/application.rb, reloaded under a given APP_ENV and ENV; Application.config is restored
  # afterwards.
  class ApplicationConfigTest < TestCase
    def test_domain_defaults_to_localhost
      assert_equal("localhost", configured(:domain, env: "development", APP_DOMAIN: nil))
      assert_equal("example.com", configured(:domain, env: "development", APP_DOMAIN: "example.com"))
    end

    def test_domain_is_required_in_production
      assert_raises(KeyError) { configured(:domain, env: "production", APP_DOMAIN: nil, APP_SESSION_SECRET: "x") }
      assert_equal(
        "example.com",
        configured(:domain, env: "production", APP_DOMAIN: "example.com", APP_SESSION_SECRET: "x")
      )
    end

    # Returns: Application.config[key] after loading config/application.rb in environment `env`
    def configured(key, env:, **variables)
      with_config(**Application.config.to_h) do
        with_env(**variables) do
          with_singleton_method(Application, :env, -> { Environment.new(name: env) }) do
            load(Application.paths.config.join("application.rb").to_s)
            Application.config[key]
          end
        end
      end
    end
  end
end

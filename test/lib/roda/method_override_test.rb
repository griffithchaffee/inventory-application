# frozen_string_literal: true

module Application
  class MethodOverrideTest < TestCase
    include(Rack::Test::Methods)

    def app
      @app ||= Class
        .new(Roda) do
          plugin(:all_verbs)
          plugin(:method_override)
          route do |r|
            "#{r.request_method} #{r.env[Roda::RodaPlugins::MethodOverride::ORIGINAL_METHOD]}".strip
          end
        end
        .app
    end

    def test_form_post_becomes_named_verb
      %w[patch put delete DELETE].each do |method|
        post("/", {"_method" => method})

        assert_equal("#{method.upcase} POST", last_response.body, method)
      end
    end

    def test_post_without_or_with_unknown_method_stays_post
      post("/")
      assert_equal("POST", last_response.body)

      post("/", {"_method" => "get"})
      assert_equal("POST", last_response.body)
    end

    def test_only_post_is_overridden
      get("/", {"_method" => "delete"})

      assert_equal("GET", last_response.body)
    end

    def test_json_body_is_not_read
      post("/", JSON.generate({"_method" => "delete"}), {"CONTENT_TYPE" => "application/json"})

      assert_equal("POST", last_response.body)
    end

    def test_methods_option_limits_verbs
      limited = Class.new(Roda) do
        plugin(:method_override, methods: %w[delete])
        route { |r| r.request_method }
      end

      response = Rack::MockRequest.new(limited.app).post("/", params: {"_method" => "patch"})
      assert_equal("POST", response.body)
    end

    def test_unknown_methods_option_raises
      assert_raises(ArgumentError) do
        Class.new(Roda) { plugin(:method_override, methods: %w[get]) }
      end
    end
  end
end

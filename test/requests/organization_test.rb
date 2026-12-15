# frozen_string_literal: true

module Application
  # The router serves organizations from <subdomain>.example.org (APP_DOMAIN in config/.env.test);
  # host parsing is tested with the plugin in test/lib/roda/organization_test.rb.
  class OrganizationRequestTest < RequestTestCase
    def test_health_is_served_on_the_bare_domain_and_by_ip
      %w[example.org 10.0.0.5].each do |host|
        get("http://#{host}/health")

        assert_response(200, "application/json; charset=utf-8")
      end
    end

    def test_organization_is_current_for_the_request_and_reset_afterwards
      acme = Models::Organization.create!(subdomain: "acme", name: "Acme")
      set = Models::Current.method(:set)
      seen = []
      record = -> (**attributes, &block) do
        set.call(**attributes) do
          seen << Models::Current.organization
          block.call
        end
      end

      with_singleton_method(Models::Current, :set, record) { get("http://acme.example.org/users") }

      assert_response(200, "application/json; charset=utf-8")
      assert_equal([acme], seen)
      assert_nil(Models::Current.organization)
    end

    def test_unknown_subdomain_is_not_found
      get("http://nope.example.org/users")

      assert_response(404, Roda::RodaPlugins::Organization::NOT_FOUND_TYPE)
    end
  end
end

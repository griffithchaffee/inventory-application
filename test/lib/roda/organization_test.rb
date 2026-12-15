# frozen_string_literal: true

module Application
  class OrganizationPluginTest < TestCase
    include(Rack::Test::Methods)

    ORGANIZATIONS = {"acme" => "Acme"}.freeze

    def app
      @app ||= Class
        .new(Roda) do
          plugin(:organization, domain: "Example.com", find: ORGANIZATIONS.method(:[]))

          route do |_r|
            "organization=#{organization.inspect}"
          end
        end
        .freeze
        .app
    end

    def test_bare_domain_and_hosts_outside_the_domain_have_no_organization
      %w[example.com 10.0.0.5 example.org acme.example.org].each do |host|
        get("http://#{host}/")

        assert_equal("organization=nil", last_response.body, host)
      end
    end

    def test_subdomain_is_found_case_insensitively
      get("http://ACME.example.com/")

      assert_equal(%(organization="Acme"), last_response.body)
    end

    def test_unknown_or_nested_subdomains_are_not_found
      %w[nope.example.com a.acme.example.com].each do |host|
        get("http://#{host}/")

        assert_equal(404, last_response.status, host)
        assert_equal(Roda::RodaPlugins::Organization::NOT_FOUND_TYPE, last_response.headers["content-type"])
        assert_equal(Roda::RodaPlugins::Organization::NOT_FOUND_BODY, last_response.body)
      end
    end
  end
end

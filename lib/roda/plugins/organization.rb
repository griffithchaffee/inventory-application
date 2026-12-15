# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Finds the organization a request is for from its host: <subdomain>.<domain> is the
    # organization `find` returns for that subdomain. The bare domain and hosts outside the domain
    # (an IP or internal hostname, as health probes use) have none. An unknown or nested subdomain
    # gets 404. The app decides
    # what to do with it (Router sets Application::Models::Current.organization).
    #
    #   plugin(:organization, domain: "example.com", find: -> (subdomain) { Organization.find_by(subdomain:) })
    #   route { |r| Current.set(organization: organization) { r.dispatch_routes } }
    module Organization
      NOT_FOUND_TYPE = "text/plain; charset=utf-8"
      NOT_FOUND_BODY = "Unknown organization"

      # domain: the app's domain (Application.config.domain); compared case-insensitively
      # find: callable taking a subdomain, returning the organization or nil
      def self.configure(app, domain:, find:)
        app.opts[:organization_domain] = domain.to_s.downcase
        app.opts[:organization_suffix] = ".#{app.opts[:organization_domain]}"
        app.opts[:organization_find] = find
      end

      module InstanceMethods
        # The request's organization (call it once per request; each call looks it up).
        #
        #   example.com           => nil (bare domain)
        #   10.0.0.5, other.org   => nil (outside the domain)
        #   acme.example.com      => find.call("acme")
        #   nope.example.com      => halts 404 (find returned nil)
        #   a.b.example.com       => halts 404 (find gets "a.b", which no organization has)
        #
        # Returns: what find returned, or nil when the host is not a subdomain
        def organization
          host = request.host.to_s.downcase
          return unless host.end_with?(opts[:organization_suffix])

          opts[:organization_find].call(host.delete_suffix(opts[:organization_suffix])) || halt_unknown_organization
        end

        def halt_unknown_organization
          response.status = 404
          response["content-type"] = NOT_FOUND_TYPE
          response.write(NOT_FOUND_BODY)
          request.halt
        end
      end
    end

    register_plugin(:organization, Organization)
  end
end

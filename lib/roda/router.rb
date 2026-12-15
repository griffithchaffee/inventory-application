# frozen_string_literal: true

module Application
  # The Rack application. Routes live in app/routes/*.rb, which reopen this
  # class and call define_controller_routes; config.ru freezes it.
  class Router < Roda
    SECURITY_HEADERS = {
      "content-type" => "text/html; charset=utf-8",
      "x-content-type-options" => "nosniff",
      "x-frame-options" => "DENY",
      "referrer-policy" => "strict-origin-when-cross-origin",
      "content-security-policy" => "default-src 'self'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'; object-src 'none'"
    }.freeze

    NOT_FOUND_TYPE = "text/plain; charset=utf-8"
    NOT_FOUND_BODY = "Not Found"

    plugin(:response_time, logger: Application.logger)
    plugin(:default_headers, SECURITY_HEADERS)
    plugin(:all_verbs)
    plugin(:method_override)
    plugin(:halt)
    plugin(:action_dispatch, actions_module: -> { Actions }, controllers_module: -> { Controllers })
    plugin(:controller_routes)
    plugin(
      :organization,
      domain: Application.config.domain,
      find: -> (subdomain) { Models::Organization.find_by(subdomain: subdomain) }
    )

    plugin(:not_found) do
      response["content-type"] = NOT_FOUND_TYPE
      NOT_FOUND_BODY
    end

    # Current.organization is set for the request and reset afterwards, whatever ran inside: the
    # request boundary, so per-request state can never reach the next request on this thread.
    route do |r|
      Models::Current.set(organization: organization) { r.dispatch_routes }
    ensure
      Models::Current.reset
    end
  end
end

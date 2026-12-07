# frozen_string_literal: true

require("json")

module Application
  module Actions
    # Base for every action. One action class per route; the route calls
    # #render, whose return value is the response body.
    class AbstractAction
      JSON_CONTENT_TYPE = "application/json; charset=utf-8"
      HTML_CONTENT_TYPE = "text/html; charset=utf-8"

      attr_reader(:request)

      delegate(:response, :route_params, :controller_instance, to: :request)

      def initialize(request:)
        self.request = request
      end

      def render
        raise NotImplementedError, "#{self.class} must implement #render"
      end

      private

      attr_writer(:request)

      def render_json(payload, status: 200)
        response.status = status
        response["content-type"] = JSON_CONTENT_TYPE
        JSON.generate(payload)
      end

      def render_html(body, status: 200)
        response.status = status
        response["content-type"] = HTML_CONTENT_TYPE
        body
      end

      # 303 so the browser follows a form POST/PATCH/DELETE with a GET.
      def render_redirect(location, status: 303)
        response.status = status
        response["location"] = location
        ""
      end

      def escape_html(value)
        Rack::Utils.escape_html(value.to_s)
      end
    end
  end
end

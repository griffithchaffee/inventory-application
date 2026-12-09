# frozen_string_literal: true

require("json")

module Application
  module Actions
    # Base for every action. One action class per route; the route calls
    # #render, whose return value is the response body.
    class AbstractAction
      JSON_CONTENT_TYPE = "application/json; charset=utf-8"
      HTML_CONTENT_TYPE = "text/html; charset=utf-8"

      # untyped: the Roda request (Application::Router::RodaRequest)
      attr_accessor(:request) #: untyped

      delegate(:response, :route_params, :controller_instance, to: :request)

      # @rbs request: untyped -- the Roda request (r)
      # @rbs return: void
      def initialize(request:)
        self.request = request
      end

      # Subclasses set the status and content type through the render_* helpers.
      #
      # @rbs return: String -- the response body
      def render
        raise(NotImplementedError, "#{self.class} must implement #render")
      end

      #   render_json({status: "ok"})                     # => '{"status":"ok"}', 200, application/json
      #   render_json({error: "not found"}, status: 404)  # => '{"error":"not found"}', 404
      #
      # @rbs payload: untyped -- anything JSON.generate accepts (Hash, Array, String, ...)
      # @rbs status: Integer
      # @rbs return: String -- the JSON body
      def render_json(payload, status: 200)
        response.status = status
        response["content-type"] = JSON_CONTENT_TYPE
        JSON.generate(payload)
      end

      # @rbs body: String -- HTML; escape interpolated values with escape_html
      # @rbs status: Integer
      # @rbs return: String -- body, unchanged
      def render_html(body, status: 200)
        response.status = status
        response["content-type"] = HTML_CONTENT_TYPE
        body
      end

      # 303 so the browser follows a form POST/PATCH/DELETE with a GET.
      #
      #   render_redirect("/users")              # 303, location: /users, empty body
      #   render_redirect("/login", status: 302)
      #
      # @rbs location: String -- path or URL
      # @rbs status: Integer
      # @rbs return: String -- "" (redirects have no body)
      def render_redirect(location, status: 303)
        response.status = status
        response["location"] = location
        ""
      end

      #   escape_html(%(<a href="x">))  # => "&lt;a href=&quot;x&quot;&gt;"
      #   escape_html(7)                # => "7"
      #
      # @rbs value: untyped -- converted with #to_s
      # @rbs return: String
      def escape_html(value)
        Rack::Utils.escape_html(value.to_s)
      end
    end
  end
end

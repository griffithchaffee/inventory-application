# frozen_string_literal: true

require("json")

module Application
  module Actions
    # Base for every action. One action class per route; the route calls
    # #render, whose return value is the response body.
    class AbstractAction
      JSON_CONTENT_TYPE = "application/json; charset=utf-8"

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
    end
  end
end

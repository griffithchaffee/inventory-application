# frozen_string_literal: true

module Application
  module Controllers
    # Base for every controller. A controller holds behavior shared by all of
    # its actions; one instance per request (r.controller_instance).
    class AbstractController
      # The Roda request (Application::Router::RodaRequest).
      attr_accessor(:request)

      # request: the Roda request (r)
      def initialize(request:)
        self.request = request
      end
    end
  end
end

# frozen_string_literal: true

module Application
  module Controllers
    # Base for every controller. A controller holds behavior shared by all of
    # its actions; one instance per request (r.controller_instance).
    class AbstractController
      # untyped: the Roda request (Application::Router::RodaRequest)
      attr_accessor(:request) #: untyped

      # @rbs request: untyped -- the Roda request (r)
      # @rbs return: void
      def initialize(request:)
        self.request = request
      end
    end
  end
end

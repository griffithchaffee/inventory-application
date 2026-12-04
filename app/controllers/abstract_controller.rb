# frozen_string_literal: true

module Application
  module Controllers
    # Base for every controller. A controller holds behavior shared by all of
    # its actions; one instance per request (r.controller_instance).
    class AbstractController
      attr_reader(:request)

      def initialize(request:)
        self.request = request
      end

      private

      attr_writer(:request)
    end
  end
end

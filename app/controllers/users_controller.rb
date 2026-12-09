# frozen_string_literal: true

module Application
  module Controllers
    # Shared by every Actions::Users::* action (lookups, params, auth checks).
    class UsersController < AbstractController
      # The :id route param as a String, unconverted (docs/decisions.md: Route params are strings).
      def user_id
        request.route_params.fetch("id")
      end
    end
  end
end

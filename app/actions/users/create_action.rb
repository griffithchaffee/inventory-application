# frozen_string_literal: true

module Application
  module Actions
    module Users
      # POST /users
      class CreateAction < AbstractAction
        # @rbs return: String -- the response body
        def render
          render_redirect("/users")
        end
      end
    end
  end
end

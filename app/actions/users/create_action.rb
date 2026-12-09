# frozen_string_literal: true

module Application
  module Actions
    module Users
      # POST /users
      class CreateAction < AbstractAction
        def render
          render_redirect("/users")
        end
      end
    end
  end
end

# frozen_string_literal: true

module Application
  module Actions
    module Users
      # PATCH /users/:id (or POST with _method=patch)
      class UpdateAction < AbstractAction
        def render
          render_redirect("/users/#{controller_instance.user_id}")
        end
      end
    end
  end
end

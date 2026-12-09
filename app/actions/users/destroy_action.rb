# frozen_string_literal: true

module Application
  module Actions
    module Users
      # DELETE /users/:id (or POST with _method=delete)
      class DestroyAction < AbstractAction
        def render
          render_redirect("/users")
        end
      end
    end
  end
end

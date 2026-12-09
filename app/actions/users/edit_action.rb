# frozen_string_literal: true

module Application
  module Actions
    module Users
      # GET /users/:id/edit: forms that reach UpdateAction (PATCH) and
      # DestroyAction (DELETE) through the _method field (method_override plugin).
      class EditAction < AbstractAction
        # @rbs return: String -- the response body
        def render
          path = escape_html("/users/#{controller_instance.user_id}")
          render_html(
            <<~HTML
              <form method="post" action="#{path}">
                <input type="hidden" name="_method" value="patch">
                <button type="submit">Update user</button>
              </form>
              <form method="post" action="#{path}">
                <input type="hidden" name="_method" value="delete">
                <button type="submit">Delete user</button>
              </form>
            HTML
          )
        end
      end
    end
  end
end

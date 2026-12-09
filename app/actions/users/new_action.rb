# frozen_string_literal: true

module Application
  module Actions
    module Users
      # GET /users/new: form that POSTs to CreateAction.
      class NewAction < AbstractAction
        # @rbs return: String -- the response body
        def render
          render_html(
            <<~HTML
              <form method="post" action="/users">
                <button type="submit">Create user</button>
              </form>
            HTML
          )
        end
      end
    end
  end
end

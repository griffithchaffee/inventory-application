# frozen_string_literal: true

module Application
  module Actions
    module Users
      # GET /users
      class IndexAction < AbstractAction
        # @rbs return: String -- the response body
        def render
          users = [] #: Array[untyped]
          render_json({action: "index", users: users})
        end
      end
    end
  end
end

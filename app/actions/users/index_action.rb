# frozen_string_literal: true

module Application
  module Actions
    module Users
      # GET /users
      class IndexAction < AbstractAction
        def render
          render_json({action: "index", users: []})
        end
      end
    end
  end
end

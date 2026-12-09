# frozen_string_literal: true

module Application
  module Actions
    module Users
      # GET /users/:id
      class ShowAction < AbstractAction
        # @rbs return: String -- the response body
        def render
          render_json({action: "show", id: controller_instance.user_id})
        end
      end
    end
  end
end

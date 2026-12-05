# frozen_string_literal: true

module Application
  module Actions
    module Health
      # GET /health: 200 when the database answers, 503 otherwise.
      class ShowAction < AbstractAction
        def render
          database = Application.database.available?
          binding.pry
          render_json(
            {
              status: database ? "ok" : "unavailable",
              version: Application.version.to_s,
              database: database,
            },
            status: database ? 200 : 503
          )
        end
      end
    end
  end
end

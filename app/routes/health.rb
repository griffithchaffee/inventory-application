# frozen_string_literal: true

module Application
  class Router
    define_controller_routes(:health) do
      get("/health", action: :show)
    end
  end
end

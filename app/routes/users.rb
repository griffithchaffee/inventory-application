# frozen_string_literal: true

module Application
  class Router
    define_controller_routes(:users) do
      get("/users", action: :index)
      post("/users", action: :create)
      get("/users/new", action: :new)
      get("/users/:id", action: :show)
      patch("/users/:id", action: :update)
      delete("/users/:id", action: :destroy)
      get("/users/:id/edit", action: :edit)
    end
  end
end

# frozen_string_literal: true

module Application
  class ActionDispatchTest < TestCase
    include(Rack::Test::Methods)

    module FakeControllers
      class WidgetsController < Controllers::AbstractController
      end
    end

    module FakeActions
      module Widgets
        %w[Index New Show Edit Create Update Destroy].each do |name|
          const_set(
            "#{name}Action",
            Class.new(Actions::AbstractAction) do
              define_method(:render) {
                "#{name} #{route_params["id"]} #{controller_instance.class.name.demodulize}".strip
              }
            end
          )
        end
      end
    end

    def app
      @app ||= Class
        .new(Roda) do
          plugin(:all_verbs)
          plugin(:action_dispatch, actions_module: -> { FakeActions }, controllers_module: -> { FakeControllers })
          route do |r|
            r.on("widgets") { r.build_rest_actions(namespace: "Widgets", except: %w[destroy]) }
            r.on("unset") { r.action_instance }
          end
        end
        .app
    end

    def test_rest_routes
      {
        [:get, "/widgets"] => "Index  WidgetsController",
        [:get, "/widgets/new"] => "New  WidgetsController",
        [:post, "/widgets"] => "Create  WidgetsController",
        [:get, "/widgets/7"] => "Show 7 WidgetsController",
        [:get, "/widgets/7/edit"] => "Edit 7 WidgetsController",
        [:patch, "/widgets/7"] => "Update 7 WidgetsController"
      }.each do |(verb, path), body|
        public_send(verb, path)
        assert_equal(body, last_response.body, "#{verb} #{path}")
      end
    end

    def test_excluded_action_is_not_routed
      delete("/widgets/7")

      assert_equal(404, last_response.status)
    end

    def test_missing_action_class_raises
      assert_raises(KeyError) { get("/unset") }
    end

    def test_unknown_rest_action_raises
      roda = Class.new(Roda) do
        plugin(:action_dispatch, actions_module: -> { FakeActions }, controllers_module: -> { FakeControllers })
        route { |r| r.build_rest_actions(namespace: "Widgets", only: %w[list]) }
      end

      assert_raises(ArgumentError) { Rack::MockRequest.new(roda.app).get("/") }
    end
  end
end

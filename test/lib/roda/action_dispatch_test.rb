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
        class ShowAction < Actions::AbstractAction
          def render
            "Show #{route_params["id"]} #{controller_instance.class.name.demodulize}"
          end
        end

        class ErrorAction < Actions::AbstractAction
          attr_reader(:message)

          def initialize(request:, message:)
            super(request: request)
            self.message = message
          end

          def render
            "Error #{message}"
          end

          private

          attr_writer(:message)
        end
      end
    end

    def app
      @app ||= Class
        .new(Roda) do
          plugin(:action_dispatch, actions_module: -> { FakeActions }, controllers_module: -> { FakeControllers })
          route do |r|
            r.is("show") do
              r.route_params["id"] = "7"
              r.set_controller_class(FakeControllers::WidgetsController)
              r.set_action_class(FakeActions::Widgets::ShowAction)
              r.action_instance.render
            end

            r.is("error") do
              r.set_action_instance(FakeActions::Widgets::ErrorAction.new(request: r, message: "boom"))
              "#{r.action_class.name.demodulize} #{r.action_instance.render}"
            end

            r.is("no_action") { r.action_instance }
            r.is("no_controller") { r.controller_instance }
          end
        end
        .app
    end

    def test_controller_and_action_render
      get("/show")

      assert_equal("Show 7 WidgetsController", last_response.body)
    end

    def test_set_action_instance
      get("/error")

      assert_equal("ErrorAction Error boom", last_response.body)
    end

    def test_missing_action_class_raises
      assert_raises(KeyError) { get("/no_action") }
    end

    def test_missing_controller_class_raises
      assert_raises(KeyError) { get("/no_controller") }
    end
  end
end

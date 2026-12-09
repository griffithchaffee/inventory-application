# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Holds the controller and action objects for a request. The
    # controller_routes plugin sets both classes from the matched route, then
    # renders the action:
    #
    #   r.set_controller_class(Controllers::UsersController)
    #   r.set_action_class(Actions::Users::IndexAction)
    #   r.action_instance.render
    #
    # Options:
    #   actions_module:     -> { Application::Actions }
    #   controllers_module: -> { Application::Controllers }
    module ActionDispatch
      module RequestMethods
        # Path params of the matched route, by name: {"id" => "7"} for /users/:id. Always Strings.
        def route_params
          @route_params ||= {}
        end

        # controller_class: a Controllers::*Controller
        def set_controller_class(controller_class)
          @controller_instance = nil
          @controller_class = controller_class
        end

        # action_class: an Actions::*::*Action
        def set_action_class(action_class)
          @action_instance = nil
          @action_class = action_class
        end

        def controller_class
          @controller_class ||
            raise(
              KeyError,
              "#{self.class}: no controller class set for #{request_method} #{path}; call r.set_controller_class first"
            )
        end

        def action_class
          @action_class ||
            raise(
              KeyError,
              "#{self.class}: no action class set for #{request_method} #{path}; call r.set_action_class first"
            )
        end

        # Returns: an instance of controller_class
        def controller_instance
          @controller_instance ||= controller_class.new(request: self)
        end

        # Returns: an instance of action_class
        def action_instance
          @action_instance ||= action_class.new(request: self)
        end
      end

      # app: the Roda class loading the plugin
      # actions_module: called at route definition, after Zeitwerk has loaded app/
      def self.configure(app, actions_module:, controllers_module:)
        app.opts[:actions_module] = actions_module
        app.opts[:controllers_module] = controllers_module
      end
    end

    register_plugin(:action_dispatch, ActionDispatch)
  end
end

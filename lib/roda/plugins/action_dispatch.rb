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
        def route_params
          @route_params ||= {}
        end

        def set_controller_class(controller_class)
          @controller_instance = nil
          @controller_class = controller_class
        end

        def set_action_class(action_class)
          @action_instance = nil
          @action_class = action_class
        end

        # For actions that need constructor arguments beyond request: (errors).
        def set_action_instance(action_instance)
          @action_class = action_instance.class
          @action_instance = action_instance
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

        def controller_instance
          @controller_instance ||= controller_class.new(request: self)
        end

        def action_instance
          @action_instance ||= action_class.new(request: self)
        end
      end

      class << self
        def configure(app, actions_module:, controllers_module:)
          app.opts[:actions_module] = actions_module
          app.opts[:controllers_module] = controllers_module
        end
      end
    end

    register_plugin(:action_dispatch, ActionDispatch)
  end
end

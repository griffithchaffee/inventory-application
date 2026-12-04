# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Connects routes to controller and action objects.
    #
    #   r.set_controller_class(Controllers::UsersController)
    #   r.set_action_class(Actions::Users::IndexAction)
    #   r.action_instance.render
    #
    # build_rest_actions(namespace: "Users", only: %w[index show]) generates the
    # REST routes below the current branch. Every generated route ends in
    # action_instance.render. Captured ids go into r.route_params["id"].
    #
    # Options:
    #   actions_module:     -> { Application::Actions }
    #   controllers_module: -> { Application::Controllers }
    module ActionDispatch
      REST_ACTIONS = %w[index new show edit create update destroy].freeze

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

        def build_rest_actions(namespace:, only: nil, except: nil)
          names = rest_action_names(only: only, except: except)
          actions = names.to_h { |name| [name, rest_action_class(namespace, name)] }
          set_controller_class(rest_controller_class(namespace)) unless @controller_class

          is do
            rest_dispatch(:get, actions["index"])
            rest_dispatch(:post, actions["create"])
          end

          is("new") { rest_dispatch(:get, actions["new"]) } if actions.key?("new")
          on(String) do |id|
            route_params["id"] = id
            is do
              rest_dispatch(:get, actions["show"])
              rest_dispatch(:patch, actions["update"])
              rest_dispatch(:delete, actions["destroy"])
            end

            is("edit") { rest_dispatch(:get, actions["edit"]) }
          end
        end

        private

        def rest_dispatch(verb, action_class)
          return unless action_class

          public_send(verb) do
            set_action_class(action_class)
            action_instance.render
          end
        end

        def rest_action_names(only:, except:)
          requested = only ? Array(only).map(&:to_s) : REST_ACTIONS
          unknown = (requested + Array(except).map(&:to_s)) - REST_ACTIONS
          if unknown.any?
            raise(
              ArgumentError,
              "build_rest_actions: unknown actions #{unknown.inspect}; expected #{REST_ACTIONS.inspect}"
            )
          end

          requested - Array(except).map(&:to_s)
        end

        def rest_action_class(namespace, name)
          actions_module = roda_class.opts[:actions_module].call
          constant = "#{namespace}::#{name.camelize}Action"
          actions_module.const_get(constant)
        rescue NameError => error
          raise(
            NameError,
            "build_rest_actions: #{actions_module}::#{constant} is not defined (#{error.message}); " \
              "add it or remove #{name.inspect} from only:/except:"
          )
        end

        def rest_controller_class(namespace)
          controllers_module = roda_class.opts[:controllers_module].call
          controllers_module.const_get("#{namespace}Controller")
        rescue NameError
          raise(
            NameError,
            "build_rest_actions: #{controllers_module}::#{namespace}Controller is not defined"
          )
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

# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Route table DSL. Each route file names a controller and lists its routes
    # with full paths; :name segments capture into r.route_params["name"].
    #
    #   define_controller_routes(:users) do
    #     get("/users", action: :index)               # Actions::Users::IndexAction
    #     get("/users/:id/edit", action: :edit)       # Actions::Users::EditAction
    #     get("/errors/user_not_found", action: :user_not_found)
    #   end
    #
    # :users resolves Controllers::UsersController and Actions::Users::<Action>Action
    # when the route is defined, so a missing class fails at boot. The route
    # block calls r.dispatch_routes; routes for the request's verb are tried in
    # definition order and the first match renders its action. No match → nil
    # (404). Router.controller_routes lists every route.
    #
    # Load after action_dispatch; uses its actions_module:/controllers_module: options.
    module ControllerRoutes
      VERBS = %w[GET POST PUT PATCH DELETE].freeze
      SEPARATOR = "/"
      PARAM_PREFIX = ":"
      SEGMENT_PATTERN = "([^/]+)"

      Route = Data.define(:verb, :path, :controller, :action, :controller_class, :action_class, :pattern, :param_names)

      # self inside define_controller_routes blocks: one method per verb.
      class Builder
        attr_reader(:router_class, :controller)

        def initialize(router_class:, controller:)
          self.router_class = router_class
          self.controller = controller
        end

        VERBS.each do |verb|
          define_method(verb.downcase) do |path, action:|
            router_class.add_controller_route(controller: controller, verb: verb, path: path, action: action)
          end
        end

        private

        attr_writer(:router_class, :controller)
      end

      module ClassMethods
        def define_controller_routes(controller, &block)
          raise ArgumentError, "define_controller_routes(#{controller.inspect}) requires a block" unless block

          Builder.new(router_class: self, controller: controller).instance_exec(&block)
        end

        def controller_routes
          opts[:controller_routes]
        end

        def add_controller_route(controller:, verb:, path:, action:)
          path = path.to_s
          unless path.start_with?(SEPARATOR)
            raise(
              ArgumentError,
              "#{self}: route path #{path.inspect} must start with #{SEPARATOR.inspect}"
            )
          end

          if controller_routes.any? { |route| route.verb == verb && route.path == path }
            raise(
              ArgumentError,
              "#{self}: #{verb} #{path} is already defined"
            )
          end

          segments = path.split(SEPARATOR).reject(&:empty?)
          param_names = segments.filter_map { |segment|
            segment.delete_prefix(PARAM_PREFIX) if segment.start_with?(PARAM_PREFIX)
          }
          source = segments.map { |segment|
            segment.start_with?(PARAM_PREFIX) ? SEGMENT_PATTERN : Regexp.escape(segment)
          }
          route = Route.new(
            verb: verb,
            path: path,
            controller: controller.to_sym,
            action: action.to_sym,
            controller_class: controller_route_class(controller),
            action_class: action_route_class(controller, action),
            pattern: /\A\/#{source.join(SEPARATOR)}\z/,
            param_names: param_names.freeze
          )

          opts[:controller_routes] = (controller_routes + [route]).freeze
          route
        end

        private

        def controller_route_class(controller)
          controllers_module = opts[:controllers_module].call
          controllers_module.const_get("#{controller.to_s.camelize}Controller")
        rescue NameError
          raise(
            NameError,
            "#{self}: #{controllers_module}::#{controller.to_s.camelize}Controller is not defined; add app/controllers/#{controller}_controller.rb"
          )
        end

        def action_route_class(controller, action)
          actions_module = opts[:actions_module].call
          actions_module.const_get("#{controller.to_s.camelize}::#{action.to_s.camelize}Action")
        rescue NameError
          raise(
            NameError,
            "#{self}: #{actions_module}::#{controller.to_s.camelize}::#{action.to_s.camelize}Action is not defined; add app/actions/#{controller}/#{action}_action.rb"
          )
        end
      end

      module RequestMethods
        def dispatch_routes
          path = remaining_path.empty? ? SEPARATOR : remaining_path
          roda_class.controller_routes.each do |route|
            next unless route.verb == request_method

            match = route.pattern.match(path)
            next unless match

            route.param_names.zip(match.captures).each { |name, value| route_params[name] = value }
            set_controller_class(route.controller_class)
            set_action_class(route.action_class)
            return action_instance.render
          end

          nil
        end
      end

      class << self
        def configure(app)
          unless app.opts[:actions_module] && app.opts[:controllers_module]
            raise(
              ArgumentError,
              "#{self}: load the action_dispatch plugin (actions_module:, controllers_module:) first"
            )
          end

          app.opts[:controller_routes] ||= [].freeze
        end
      end
    end

    register_plugin(:controller_routes, ControllerRoutes)
  end
end

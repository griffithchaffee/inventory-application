# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Route table DSL. Each route file names a controller and lists its routes
    # with full paths; :name segments capture into r.route_params["name"].
    #
    #   define_controller_routes(:users) do
    #     get("/users", action: :index)               # Actions::Users::IndexAction
    #     get("/users/:id/edit", action: :edit)       # Actions::Users::EditAction
    #     get("/profile", action: :profile)            # any prefix, not only /users
    #   end
    #
    # :users resolves Controllers::UsersController and Actions::Users::<Action>Action
    # when the route is defined, so a missing class fails at boot.
    #
    # Routes compile into Roda's hash_branches/hash_paths tables, so a request
    # costs one hash lookup per path segment however many routes exist. At each
    # segment a static match wins over a :param, and there is no backtracking.
    # Params are always raw Strings (any non-empty segment, not URL-decoded);
    # converting them is the controller's or action's job. No match → 404.
    #
    # Load after action_dispatch; uses its actions_module:/controllers_module: options.
    module ControllerRoutes
      VERBS = %w[GET POST PUT PATCH DELETE].freeze #: Array[String]
      SEPARATOR = "/"
      PARAM_PREFIX = ":"
      # Stands in for every :param segment in a namespace.
      PARAM_SEGMENT = ":"

      # One defined route; kept only for listing (Router.controller_routes, bin/routes).
      # (Data.define is not typed by Steep's inline mode, so methods refer to it as untyped.)
      Route = Data.define(:verb, :path, :controller, :action, :controller_class, :action_class)

      # self inside define_controller_routes blocks: one method per verb.
      class Builder
        # untyped: the Roda subclass (Application::Router)
        attr_accessor(:router_class) #: untyped
        attr_accessor(:controller) #: Symbol | String

        # @rbs router_class: untyped -- the Roda class the routes are added to
        # @rbs controller: Symbol | String -- :users for Controllers::UsersController
        # @rbs return: void
        def initialize(router_class:, controller:)
          self.router_class = router_class
          self.controller = controller
        end

        VERBS.each do |verb|
          define_method(verb.downcase) do |path, action:|
            router_class.add_controller_route(controller: controller, verb: verb, path: path, action: action)
          end
        end
      end

      module ClassMethods
        # See the module comment for an example. controller is :users for Controllers::UsersController;
        # the block runs with a Builder as self and calls get("/users", action: :index) and the other verbs.
        #
        # @rbs (Symbol | String controller) { () [self: Builder] -> void } -> void
        def define_controller_routes(controller, &block)
          raise(ArgumentError, "define_controller_routes(#{controller.inspect}) requires a block") unless block

          Builder.new(router_class: self, controller: controller).instance_exec(&block)
        end

        # Every route in definition order. Requests never read it.
        #
        # @rbs return: Array[untyped] -- Route values
        def controller_routes
          opts[:controller_routes]
        end

        # add_controller_route(controller: :users, verb: "GET", path: "/users/:id/edit", action: :edit)
        # registers:
        #   hash_branch("", "users")               → r.dispatch_routes("/users")
        #   (":id" needs nothing; r.dispatch_routes always tries a param segment)
        #   hash_branch("/users/:", "edit")        → r.dispatch_routes("/users/:/edit")
        #   hash_path("GET /users/:/edit", "")     → route_params {"id" => ...}, render EditAction
        #
        # @rbs controller: Symbol | String
        # @rbs verb: String -- one of VERBS
        # @rbs path: String | Symbol -- starts with "/"; ":name" segments become route_params["name"]
        # @rbs action: Symbol | String -- :edit for Actions::<Controller>::EditAction
        # @rbs return: untyped -- the Route added
        def add_controller_route(controller:, verb:, path:, action:)
          path = path.to_s
          unless path.start_with?(SEPARATOR)
            raise(
              ArgumentError,
              "#{self}: route path #{path.inspect} must start with #{SEPARATOR.inspect}"
            )
          end

          route = Route.new(
            verb: verb,
            path: path,
            controller: controller.to_sym,
            action: action.to_sym,
            controller_class: route_class(
              :controllers_module,
              "#{controller.to_s.camelize}Controller",
              "app/controllers/#{controller}_controller.rb"
            ),
            action_class: route_class(
              :actions_module,
              "#{controller.to_s.camelize}::#{action.to_s.camelize}Action",
              "app/actions/#{controller}/#{action}_action.rb"
            )
          )

          segments = path.split(SEPARATOR).reject(&:empty?)
          namespace = segments.reduce("") do |parent, segment|
            if segment.start_with?(PARAM_PREFIX)
              "#{parent}#{SEPARATOR}#{PARAM_SEGMENT}"
            else
              child = "#{parent}#{SEPARATOR}#{segment}"
              hash_branch(parent, segment) { |r| r.dispatch_routes(child) }
              child
            end
          end

          add_route_end(route, namespace, segments)

          opts[:controller_routes] = (controller_routes + [route]).freeze
          route
        end

        # The request's remaining path once every segment has matched: "" for
        # "/users/:id", but "/" for the root route "/" (no segment consumed it).
        #
        #   add_route_end(route(GET "/users/:id"), "/users/:", ["users", ":id"])
        #   # => hash_path("GET /users/:", "") { params ["7"] → route_params {"id" => "7"} }
        #
        # @rbs route: untyped -- a Route
        # @rbs namespace: String -- the path with every :param segment replaced by ":"
        # @rbs segments: Array[String] -- the route path split on "/"
        # @rbs return: void
        def add_route_end(route, namespace, segments)
          verb_namespace = "#{route.verb} #{namespace}"
          end_of_path = segments.empty? ? SEPARATOR : ""
          if hash_paths[verb_namespace]&.key?(end_of_path)
            raise(
              ArgumentError,
              "#{self}: #{route.verb} #{route.path} matches the same requests as an earlier route (#{route.verb} #{namespace})"
            )
          end

          param_names = segments.filter_map { |segment|
            segment.delete_prefix(PARAM_PREFIX) if segment.start_with?(PARAM_PREFIX)
          }
          hash_path(verb_namespace, end_of_path) do |r|
            param_names.zip(r.route_param_values).each { |name, value| r.route_params[name] = value }
            r.set_controller_class(route.controller_class)
            r.set_action_class(route.action_class)
            r.action_instance.render
          end
        end

        #   route_class(:actions_module, "Users::EditAction", "app/actions/users/edit_action.rb")
        #   # => Application::Actions::Users::EditAction, or NameError naming the file to add
        #
        # @rbs module_option: Symbol -- :actions_module or :controllers_module
        # @rbs constant_name: String -- relative to that module
        # @rbs file: String -- the file to name in the error
        # @rbs return: Class
        def route_class(module_option, constant_name, file)
          constant_module = opts[module_option].call
          constant_module.const_get(constant_name)
        rescue NameError
          raise(
            NameError,
            "#{self}: #{constant_module}::#{constant_name} is not defined; add #{file}"
          )
        end
      end

      module RequestMethods
        # @rbs @route_param_values: Array[String]?

        # Called from the route block with no argument; recurses one segment at
        # a time. GET /users/7/edit:
        #   dispatch_routes("")            hash_branches → "users"
        #   dispatch_routes("/users")      no static "7" → on(String) captures "7"
        #   dispatch_routes("/users/:")    hash_branches → "edit"
        #   dispatch_routes("/users/:/edit") hash_paths("GET /users/:/edit") renders
        # Each match halts the request, so a dead end returns nil (404).
        #
        # @rbs namespace: String -- the matched path so far, :param segments as ":"
        # @rbs return: untyped -- nil when no route matches
        def dispatch_routes(namespace = "")
          hash_paths("#{request_method} #{namespace}")
          hash_branches(namespace)
          on(String) do |value|
            route_param_values << value
            dispatch_routes("#{namespace}#{SEPARATOR}#{PARAM_SEGMENT}")
          end
        end

        # Param segment values in path order ("/users/7/edit" → ["7"]); the
        # matched route names them into route_params.
        #
        # @rbs return: Array[String]
        def route_param_values
          @route_param_values ||= []
        end
      end

      # @rbs app: untyped -- the Roda class loading the plugin
      # @rbs return: void
      def self.load_dependencies(app)
        app.plugin(:hash_branches)
        app.plugin(:hash_paths)
      end

      # @rbs app: untyped -- the Roda class loading the plugin
      # @rbs return: void
      def self.configure(app)
        unless app.opts[:actions_module] && app.opts[:controllers_module]
          raise(
            ArgumentError,
            "#{self}: load the action_dispatch plugin (actions_module:, controllers_module:) first"
          )
        end

        routes = [] #: Array[untyped]
        app.opts[:controller_routes] ||= routes.freeze
      end
    end

    register_plugin(:controller_routes, ControllerRoutes)
  end
end

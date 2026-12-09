# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Lets HTML forms reach PATCH/PUT/DELETE routes. Browsers only submit GET
    # and POST, so a form POSTs with a hidden field naming the real verb:
    #
    #   <form method="post" action="/users/7">
    #     <input type="hidden" name="_method" value="patch">
    #
    # Before routing, a form-encoded POST whose _method is one of the allowed
    # verbs has REQUEST_METHOD rewritten; the original is kept in
    # env["rack.methodoverride.original_method"]. Other requests are untouched.
    #
    # Options:
    #   methods: %w[PATCH PUT DELETE]   # verbs a POST may become
    module MethodOverride
      PARAM = "_method"
      ORIGINAL_METHOD = "rack.methodoverride.original_method"
      DEFAULT_METHODS = %w[PATCH PUT DELETE].freeze #: Array[String]

      module RequestMethods
        # @rbs scope: untyped -- the Roda instance
        # @rbs env: Hash[String, untyped] -- the Rack env
        # @rbs return: void
        def initialize(scope, env)
          super
          override_request_method
        end

        # @rbs return: void
        def override_request_method
          return unless env["REQUEST_METHOD"] == "POST" && form_data?

          method = self.POST()[PARAM].to_s.upcase
          return unless roda_class.opts[:method_override_methods].include?(method)

          env[ORIGINAL_METHOD] = env["REQUEST_METHOD"]
          env["REQUEST_METHOD"] = method
        rescue Rack::Utils::InvalidParameterError,
               Rack::Utils::ParameterTypeError,
               Rack::QueryParser::ParamsTooDeepError,
               EOFError
          nil
        end
      end

      #   plugin(:method_override)                    # PATCH, PUT and DELETE
      #   plugin(:method_override, methods: %w[patch]) # only PATCH (case-insensitive)
      #   plugin(:method_override, methods: %w[GET])   # ArgumentError: unknown methods ["GET"]
      #
      # @rbs app: untyped -- the Roda class loading the plugin
      # @rbs methods: Array[String | Symbol] -- a subset of DEFAULT_METHODS
      # @rbs return: void
      def self.configure(app, methods: DEFAULT_METHODS)
        methods = methods.map { |method| method.to_s.upcase }
        unknown = methods - DEFAULT_METHODS
        if unknown.any?
          raise(
            ArgumentError,
            "#{self}: unknown methods #{unknown.inspect}; expected some of #{DEFAULT_METHODS.inspect}"
          )
        end

        app.opts[:method_override_methods] = methods.freeze
      end
    end

    register_plugin(:method_override, MethodOverride)
  end
end

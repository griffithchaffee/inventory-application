# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Installs middleware that assigns a request id (X-Request-Id, generated
    # when absent or malformed) and writes one structured log line per request:
    # method, path, format, status, duration in ms, and request id.
    #
    #   plugin(:response_time, logger: Application.logger)
    module ResponseTime
      REQUEST_ID_HEADER = "x-request-id"
      REQUEST_ID_ENV = "HTTP_X_REQUEST_ID"
      VALID_REQUEST_ID = /\A[A-Za-z0-9\-_.]{1,128}\z/ #: Regexp

      class Middleware
        # untyped: the next Rack app (responds to #call(env))
        attr_accessor(:app) #: untyped
        attr_accessor(:logger) #: Logger

        # @rbs app: untyped -- the next Rack app
        # @rbs logger: Logger
        # @rbs return: void
        def initialize(app, logger:)
          self.app = app
          self.logger = logger
        end

        # @rbs env: Hash[String, untyped] -- the Rack env
        # @rbs return: Array[untyped] -- the Rack response [status, headers, body], with x-request-id set
        def call(env)
          started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          method = env["REQUEST_METHOD"]
          path = env["PATH_INFO"]
          request_id = env[REQUEST_ID_ENV].to_s
          request_id = SecureRandom.uuid unless VALID_REQUEST_ID.match?(request_id)
          env[REQUEST_ID_ENV] = request_id

          status, headers, body = app.call(env)
          headers[REQUEST_ID_HEADER] = request_id
          [status, headers, body]
        ensure
          duration = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round(2)
          logger.info do
            "method=#{method} path=#{path} format=#{env[MimeTypeToFormatType::ENV_FORMAT_TYPE] || "-"} " \
              "status=#{status || 500} duration_ms=#{duration} request_id=#{request_id}"
          end
        end
      end

      # @rbs app: untyped -- the Roda class loading the plugin
      # @rbs logger: Logger
      # @rbs return: void
      def self.configure(app, logger:)
        app.use(Middleware, logger: logger)
      end
    end

    register_plugin(:response_time, ResponseTime)
  end
end

# frozen_string_literal: true

module Application
  class ResponseTimeTest < TestCase
    def test_generates_request_id_and_logs
      output = StringIO.new
      status, headers, = middleware(output).call(Rack::MockRequest.env_for("/items"))

      assert_equal(200, status)
      assert_match(/\A\h{8}-/, headers["x-request-id"])
      assert_match(%r{method=GET path=/items format=- status=200 duration_ms=[\d.]+ request_id=}, output.string)
    end

    def test_keeps_valid_request_id_and_replaces_invalid
      _, headers, = middleware.call(Rack::MockRequest.env_for("/", "HTTP_X_REQUEST_ID" => "abc-123"))
      assert_equal("abc-123", headers["x-request-id"])

      _, headers, = middleware.call(Rack::MockRequest.env_for("/", "HTTP_X_REQUEST_ID" => "bad id!"))
      refute_equal("bad id!", headers["x-request-id"])
    end

    private

    def middleware(output = StringIO.new)
      inner = -> (_env) { [200, {}, ["ok"]] }
      Roda::RodaPlugins::ResponseTime::Middleware.new(inner, logger: Logger.new(output))
    end
  end
end

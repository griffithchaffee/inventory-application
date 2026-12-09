# frozen_string_literal: true

module Application
  # rack-test against the frozen router. (Not checked by Steep: Rack::Test::Methods has no
  # signature. The @rbs comments document the types.)
  class RequestTestCase < TestCase
    include(Rack::Test::Methods)

    # @rbs return: untyped -- the Rack app rack-test calls
    def app
      Application::Router.app
    end

    # @rbs return: untyped -- the parsed JSON (usually a Hash with String keys)
    def json_body
      JSON.parse(last_response.body)
    end

    #   assert_response(200, "application/json; charset=utf-8")
    #
    # @rbs status: Integer
    # @rbs content_type: String -- the full content-type header, charset included
    # @rbs return: void
    def assert_response(status, content_type)
      assert_equal(status, last_response.status, -> { "body: #{last_response.body[0, 500]}" })
      assert_equal(content_type, last_response.headers["content-type"])
    end
  end
end

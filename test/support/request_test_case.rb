# frozen_string_literal: true

module Application
  # rack-test against the frozen router.
  class RequestTestCase < TestCase
    include(Rack::Test::Methods)

    def app
      Application::Router.app
    end

    def json_body
      JSON.parse(last_response.body)
    end

    def assert_response(status, content_type)
      assert_equal(status, last_response.status, -> { "body: #{last_response.body[0, 500]}" })
      assert_equal(content_type, last_response.headers["content-type"])
    end
  end
end

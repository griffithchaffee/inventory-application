# frozen_string_literal: true

module Application
  class HealthTest < RequestTestCase
    def test_ok_when_database_available
      get("/health")

      assert_response(200, "application/json; charset=utf-8")
      assert_equal({"status" => "ok", "version" => Application.version.to_s, "database" => true}, json_body)
      refute_nil(last_response.headers["x-request-id"])
      assert_equal("nosniff", last_response.headers["x-content-type-options"])
    end

    def test_service_unavailable_when_database_down
      with_singleton_method(Application.database, :available?, -> { false }) do
        get("/health")
      end

      assert_response(503, "application/json; charset=utf-8")
      assert_equal("unavailable", json_body.fetch("status"))
    end

    def test_unknown_path_is_not_found
      get("/nope")

      assert_response(404, "text/plain; charset=utf-8")
      assert_equal("Not Found", last_response.body)
    end

    def test_wrong_verb_is_not_found
      post("/health")

      assert_equal(404, last_response.status)
    end
  end
end

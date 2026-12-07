# frozen_string_literal: true

module Application
  class UsersTest < RequestTestCase
    def test_index_and_show
      get("/users")
      assert_response(200, "application/json; charset=utf-8")
      assert_equal({"action" => "index", "users" => []}, json_body)

      get("/users/7")
      assert_response(200, "application/json; charset=utf-8")
      assert_equal({"action" => "show", "id" => "7"}, json_body)
    end

    def test_new_renders_create_form
      get("/users/new")

      assert_response(200, "text/html; charset=utf-8")
      assert_includes(last_response.body, "<form method=\"post\" action=\"/users\">")
    end

    def test_edit_renders_update_and_delete_forms
      get("/users/7/edit")

      assert_response(200, "text/html; charset=utf-8")
      assert_includes(last_response.body, "<form method=\"post\" action=\"/users/7\">")
      assert_includes(last_response.body, "name=\"_method\" value=\"patch\"")
      assert_includes(last_response.body, "name=\"_method\" value=\"delete\"")
    end

    def test_edit_escapes_id
      get("/users/a&b/edit")

      assert_includes(last_response.body, "action=\"/users/a&amp;b\"")
    end

    def test_create_redirects_to_index
      post("/users")

      assert_redirect("/users")
    end

    def test_update_redirects_to_show
      patch("/users/7")
      assert_redirect("/users/7")

      post("/users/7", {"_method" => "patch"})
      assert_redirect("/users/7")
    end

    def test_destroy_redirects_to_index
      delete("/users/7")
      assert_redirect("/users")

      post("/users/7", {"_method" => "delete"})
      assert_redirect("/users")
    end

    private

    def assert_redirect(location)
      assert_equal(303, last_response.status)
      assert_equal(location, last_response.headers["location"])
    end
  end
end

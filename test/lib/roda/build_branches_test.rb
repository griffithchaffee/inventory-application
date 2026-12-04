# frozen_string_literal: true

module Application
  class BuildBranchesTest < TestCase
    include(Rack::Test::Methods)

    def app
      @app ||= Class
        .new(Roda) do
          plugin(:build_branches)
          build_branch("/api/v1/items") { |r| r.is { "items" } }
          build_branch("/api/v1/tags") { |r| r.is { "tags" } }
          route { |r| r.hash_branches }
        end
        .app
    end

    def test_nested_branches_share_intermediate_segments
      get("/api/v1/items")
      assert_equal("items", last_response.body)

      get("/api/v1/tags")
      assert_equal("tags", last_response.body)

      get("/api/v2/items")
      assert_equal(404, last_response.status)
    end

    def test_invalid_arguments
      roda = Class.new(Roda) { plugin(:build_branches) }

      assert_raises(ArgumentError) { roda.build_branch("/x") }
      assert_raises(ArgumentError) { roda.build_branch("/") { nil } }
    end
  end
end

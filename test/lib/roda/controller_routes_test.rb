# frozen_string_literal: true

module Application
  class ControllerRoutesTest < TestCase
    include(Rack::Test::Methods)

    module FakeControllers
      class WidgetsController < Controllers::AbstractController
      end
    end

    module FakeActions
      module Widgets
        %w[Index Show Edit Destroy Root Part Catalog].each do |name|
          const_set(
            "#{name}Action",
            Class.new(Actions::AbstractAction) do
              define_method(:render) {
                "#{name} #{route_params.inspect} #{controller_instance.class.name.demodulize}"
              }
            end
          )
        end
      end
    end

    def router_class
      Class.new(Roda) do
        plugin(:all_verbs)
        plugin(:action_dispatch, actions_module: -> { FakeActions }, controllers_module: -> { FakeControllers })
        plugin(:controller_routes)
        route { |r| r.dispatch_routes }
      end
    end

    def app
      @app ||= router_class
        .tap { |router|
          router.define_controller_routes(:widgets) do
            get("/", action: :root)
            get("/widgets", action: :index)
            get("/widgets/:id", action: :show)
            delete("/widgets/:id", action: :destroy)
            get("/widgets/:id/edit", action: :edit)
            get("/widgets/:id/parts/:part_id", action: :part)
            get("/catalog", action: :catalog)
          end
        }
        .app
    end

    def test_routes_dispatch_to_actions
      {
        [:get, "/"] => "Root {} WidgetsController",
        [:get, "/widgets"] => "Index {} WidgetsController",
        [:get, "/widgets/7"] => "Show #{{"id" => "7"}.inspect} WidgetsController",
        [:delete, "/widgets/7"] => "Destroy #{{"id" => "7"}.inspect} WidgetsController",
        [:get, "/widgets/7/edit"] => "Edit #{{"id" => "7"}.inspect} WidgetsController",
        [:get, "/widgets/7/parts/9"] => "Part #{{"id" => "7", "part_id" => "9"}.inspect} WidgetsController",
        [:get, "/catalog"] => "Catalog {} WidgetsController"
      }.each do |(verb, path), body|
        public_send(verb, path)
        assert_equal(200, last_response.status, "#{verb} #{path}")
        assert_equal(body, last_response.body, "#{verb} #{path}")
      end
    end

    def test_unmatched_path_or_verb_is_not_found
      [[:get, "/widgets/7/other"], [:get, "/widgets/"], [:get, "/nope"], [:post, "/widgets"], [:patch, "/widgets/7"]].each do |
          verb,
          path
        |
        public_send(verb, path)
        assert_equal(404, last_response.status, "#{verb} #{path}")
      end
    end

    def test_static_segment_wins_over_param_in_any_order
      router = router_class
      router.define_controller_routes(:widgets) do
        get("/widgets/:id", action: :show)
        get("/widgets/edit", action: :edit)
      end

      assert_match(/\AEdit/, Rack::MockRequest.new(router.app).get("/widgets/edit").body)
      assert_match(/\AShow/, Rack::MockRequest.new(router.app).get("/widgets/7").body)
    end

    def test_no_backtracking_after_static_segment_matches
      router = router_class
      router.define_controller_routes(:widgets) do
        get("/widgets/:id/edit", action: :edit)
        get("/widgets/index/parts", action: :index)
      end

      assert_equal(404, Rack::MockRequest.new(router.app).get("/widgets/index/edit").status)
    end

    def test_param_names_can_differ_per_route_at_one_position
      router = router_class
      router.define_controller_routes(:widgets) do
        get("/widgets/:id", action: :show)
        get("/widgets/:widget_id/edit", action: :edit)
      end

      app = Rack::MockRequest.new(router.app)
      assert_equal("Show #{{"id" => "7"}.inspect} WidgetsController", app.get("/widgets/7").body)
      assert_equal("Edit #{{"widget_id" => "7"}.inspect} WidgetsController", app.get("/widgets/7/edit").body)
    end

    def test_params_are_raw_strings
      get("/widgets/a%20b")

      assert_equal("Show #{{"id" => "a%20b"}.inspect} WidgetsController", last_response.body)
    end

    def test_same_verb_and_shape_raises
      [["/widgets", "/widgets"], ["/widgets/:id", "/widgets/:widget_id"]].each do |first, second|
        assert_raises(ArgumentError, "#{first} then #{second}") do
          router_class.define_controller_routes(:widgets) do
            get(first, action: :show)
            get(second, action: :edit)
          end
        end
      end
    end

    def test_controller_routes_lists_routes
      router = router_class
      router.define_controller_routes(:widgets) { get("/widgets/:id", action: :show) }
      routes = router.controller_routes

      assert_equal(1, routes.size)
      route = routes.first
      assert_equal(["GET", "/widgets/:id", :widgets, :show], [route.verb, route.path, route.controller, route.action])
      assert_equal(FakeActions::Widgets::ShowAction, route.action_class)
      assert_equal(FakeControllers::WidgetsController, route.controller_class)
    end

    def test_missing_action_class_raises
      error = assert_raises(NameError) do
        router_class.define_controller_routes(:widgets) { get("/widgets/new", action: :new) }
      end

      assert_includes(error.message, "Widgets::NewAction")
    end

    def test_missing_controller_class_raises
      error = assert_raises(NameError) do
        router_class.define_controller_routes(:gadgets) { get("/gadgets", action: :index) }
      end

      assert_includes(error.message, "GadgetsController")
    end

    def test_relative_path_raises
      assert_raises(ArgumentError) do
        router_class.define_controller_routes(:widgets) { get("widgets", action: :index) }
      end
    end

    def test_requires_block
      assert_raises(ArgumentError) { router_class.define_controller_routes(:widgets) }
    end

    def test_requires_action_dispatch
      assert_raises(ArgumentError) { Class.new(Roda) { plugin(:controller_routes) } }
    end

    def test_subclass_routes_do_not_leak_to_parent
      parent = router_class
      child = Class.new(parent)
      child.define_controller_routes(:widgets) { get("/widgets", action: :index) }

      assert_empty(parent.controller_routes)
      assert_equal(1, child.controller_routes.size)
    end
  end
end

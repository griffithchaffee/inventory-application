# frozen_string_literal: true

load(Application.root.join("bin", "routes").to_s)

module Application
  class RoutePrinterTest < TestCase
    def test_prints_aligned_table_in_match_order
      lines = RoutePrinter.new(routes: Router.controller_routes).to_s.lines(chomp: true)

      assert_match(/\AVerb +Path +Controller#Action +Action class\z/, lines.first)
      assert_equal(Router.controller_routes.size + 1, lines.size)
      assert_match(%r{\AGET +/health +health#show +Application::Actions::Health::ShowAction\z}, lines[1])
      assert_equal(lines.first.index("Path"), lines[1].index("/health"))
      assert_equal(lines.first.index("Controller#Action"), lines[1].index("health#show"))
    end

    def test_filter_matches_path_or_controller_action
      output = RoutePrinter.new(routes: Router.controller_routes, filter: "health#").to_s

      assert_equal(2, output.lines.size)
      assert_includes(output, "/health")
    end

    def test_filter_without_matches_prints_header
      output = RoutePrinter.new(routes: Router.controller_routes, filter: "no-such-route").to_s

      assert_equal("Verb  Path  Controller#Action  Action class\n", output)
    end
  end
end

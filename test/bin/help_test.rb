# frozen_string_literal: true

require("open3")

module Application
  class HelpTest < TestCase
    # bin/ scripts that are not part of the documented workflow.
    UNDOCUMENTED = %w[firefly_server pry].freeze

    def test_prints_help_and_succeeds
      output, status = run_help

      assert_predicate(status, :success?)
      assert_includes(output, "bin/test test/lib -n /slugify/")
    end

    def test_mentions_every_bin_script
      output, _status = run_help
      scripts = Application.root.join("bin").children.map { |path| path.basename.to_s } - UNDOCUMENTED

      scripts.each { |script| assert_includes(output, "bin/#{script}", "bin/help does not mention bin/#{script}") }
    end

    private

    def run_help
      Open3.capture2(Application.root.join("bin", "help").to_s)
    end
  end
end

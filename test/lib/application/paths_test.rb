# frozen_string_literal: true

module Application
  class PathsTest < TestCase
    def test_top_level_and_app_directories
      in_tmpdir do |root|
        %w[config lib app/models app/routes .hidden].each { |directory| root.join(directory).mkpath }
        paths = Paths.new(root: root)

        assert_equal(root.join("config"), paths.config)
        assert_equal(root.join("app", "models"), paths.models)
        assert_equal(root.join("app", "routes"), paths.fetch("routes"))
        assert_equal(%i[app config lib models root routes], paths.names.sort)
        assert_respond_to(paths, :lib)
      end
    end

    def test_unknown_directory_raises
      in_tmpdir do |root|
        error = assert_raises(KeyError) { Paths.new(root: root).fetch(:missing) }
        assert_includes(error.message, "missing")
      end
    end

    def test_ambiguous_directory_raises
      in_tmpdir do |root|
        %w[views app/views].each { |directory| root.join(directory).mkpath }

        assert_raises(ArgumentError) { Paths.new(root: root) }
      end
    end

    def test_application_paths
      assert_equal(Application.root.join("app", "routes"), Application.paths.routes)
    end
  end
end

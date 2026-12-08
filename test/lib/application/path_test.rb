# frozen_string_literal: true

module Application
  class PathTest < TestCase
    def test_directories_become_nested_paths
      in_tmpdir do |root|
        %w[config app/models/concerns .hidden].each { |directory| root.join(directory).mkpath }
        root.join("README.md").write("")
        path = Path.new(root: root)

        assert_equal(root, path.root)
        assert_equal(%w[.hidden app config], path.tree.keys.map(&:to_s).sort)
        assert_instance_of(Path, path.config)
        assert_equal(root.join("config"), path.config.root)
        assert_equal(root.join("app", "models", "concerns"), path.app.models.concerns.root)
        assert_respond_to(path, :app)
        refute_respond_to(path, :missing)
      end
    end

    def test_only_limits_top_level_directories
      in_tmpdir do |root|
        %w[config lib/ruby tmp].each { |directory| root.join(directory).mkpath }
        path = Path.new(root: root, only: %w[config lib])

        assert_equal(%w[config lib], path.tree.keys.map(&:to_s).sort)
        assert_equal(root.join("lib", "ruby"), path.lib.ruby.root)
      end
    end

    def test_string_root
      in_tmpdir do |root|
        root.join("config").mkpath

        assert_equal(root.join("config"), Path.new(root: root.to_s).config.root)
      end
    end

    def test_join_is_relative_to_root
      in_tmpdir do |root|
        root.join("config").mkpath

        assert_equal(root.join("config", "database.yml"), Path.new(root: root).config.join("database.yml"))
      end
    end

    def test_unknown_directory_raises
      in_tmpdir do |root|
        error = assert_raises(NoMethodError) { Path.new(root: root).missing }
        assert_includes(error.message, "missing")
      end
    end

    def test_directory_reader_rejects_arguments
      in_tmpdir do |root|
        root.join("config").mkpath

        assert_raises(NoMethodError) { Path.new(root: root).config("extra") }
      end
    end

    def test_writers_are_private
      in_tmpdir do |root|
        refute_respond_to(Path.new(root: root), :root=)
        refute_respond_to(Path.new(root: root), :tree=)
      end
    end

    def test_application_paths
      paths = Application.paths

      assert_equal(Application.root.join("config"), paths.config.root)
      assert_equal(Application.root.join("app", "routes"), paths.routes.root)
      assert_same(paths.app.routes, paths.routes)
      refute_respond_to(paths, :test)
    end
  end
end

# frozen_string_literal: true

module Application
  class VersionTest < TestCase
    def test_loads_parts_from_yaml
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal("1.2.3", version.to_s)
        assert_equal({major: 1, minor: 2, patch: 3}, version.to_h)
      end
    end

    def test_missing_part_raises
      in_tmpdir do |directory|
        path = directory.join("version.yml")
        path.write("major: 1\nminor: 2\n")

        error = assert_raises(ArgumentError) { Version.new(path: path) }
        assert_includes(error.message, "should contain all version parts")
      end
    end

    def test_increment_bumps_part_and_resets_lower_parts
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal("1.3.0", version.increment!(minor: true).to_s)
        assert_equal("2.0.0", version.increment!(major: true).to_s)
        assert_equal("2.0.1", version.increment!(patch: true).to_s)
      end
    end

    def test_increment_sets_explicit_values
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal("1.2.7", version.increment!(patch: 7).to_s)
      end
    end

    def test_increment_false_or_nil_leaves_parts_alone
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal("1.2.3", version.increment!(major: false, minor: nil).to_s)
      end
    end

    def test_increment_resets_parts_below_an_incremented_part_even_when_false
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal("1.3.0", version.increment!(minor: true, patch: false).to_s)
      end
    end

    def test_increment_rejects_invalid_values
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        error = assert_raises(ArgumentError) { version.increment!(patch: "7") }
        assert_includes(error.message, "true, false, nil or an Integer")
      end
    end

    def test_increment_rejects_unknown_parts
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_raises(ArgumentError) { version.increment!(build: true) }
      end
    end

    def test_write_defaults_to_loaded_path
      with_version_file(major: 0, minor: 1, patch: 0) do |version|
        version.increment!(minor: true).write!

        assert_equal("0.2.0", Version.new(path: version.path).to_s)
      end
    end

    def test_equality_with_strings_hashes_and_versions
      with_version_file(major: 1, minor: 2, patch: 3) do |version|
        assert_equal(version, "1.2.3")
        assert_equal(version, {major: 1, minor: 2, patch: 3})
        assert_equal(version, Version.new(path: version.path))
        refute_equal(version, "1.2.4")
      end
    end

    private

    def with_version_file(**parts)
      in_tmpdir do |directory|
        path = directory.join("version.yml")
        path.write(YAML.dump(parts.transform_keys(&:to_s)))
        yield(Version.new(path: path))
      end
    end
  end
end

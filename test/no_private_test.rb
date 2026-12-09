# frozen_string_literal: true

module Application
  # Enforces docs/decisions.md "No private sections": RuboCop only checks the order.
  class NoPrivateTest < TestCase
    SOURCE_GLOBS = %w[app/**/*.rb lib/**/*.rb config/**/*.rb test/**/*.rb bin/*].freeze
    VISIBILITY_CALL = /^\s*(private|protected|private_class_method|public_class_method)\b/

    def test_no_visibility_modifiers
      offenses = source_files.flat_map do |file|
        File.readlines(file).each_with_index.filter_map do |line, index|
          "#{file.relative_path_from(Application.root)}:#{index + 1}" if line.match?(VISIBILITY_CALL)
        end
      end

      assert_empty(offenses, "remove private/protected (docs/decisions.md: No private sections)")
    end

    def source_files
      SOURCE_GLOBS.flat_map { |glob| Pathname.glob(Application.root.join(glob)) }.select(&:file?)
    end
  end
end

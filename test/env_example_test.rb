# frozen_string_literal: true

module Application
  # Keeps .env.example the complete list of environment variables the app reads.
  class EnvExampleTest < TestCase
    SOURCE_GLOBS = %w[app/**/*.rb lib/**/*.rb config/**/*.rb config/**/*.yml config.ru bin/*].freeze
    # Developer tooling that reads shell/Bundler variables, not app configuration.
    EXCLUDED_FILES = %w[bin/firefly_server].freeze
    ENV_REFERENCE = /ENV(?:\.fetch\(|\[)"([A-Z][A-Z0-9_]*)"/
    ENTRY = /\A([A-Z][A-Z0-9_]*)=/
    APPLICATION_SECTION = "# == Application"

    def test_every_variable_read_by_the_code_is_documented
      missing = referenced_variables - documented_variables.keys

      assert_empty(missing, "add these to .env.example")
    end

    def test_every_documented_variable_is_read_by_the_code
      unused = documented_variables.keys - referenced_variables

      assert_empty(unused, "remove these from .env.example")
    end

    def test_application_variables_are_prefixed
      application = documented_variables.select { |_name, section| section == APPLICATION_SECTION }.keys

      refute_empty(application)
      assert_empty(application.grep_v(/\AAPP_/), "application variables must start with APP_")
      assert_empty(
        documented_variables.reject { |_name, section| section == APPLICATION_SECTION }.keys.grep(/\AAPP_/),
        "APP_ variables belong in the application section"
      )
    end

    private

    def referenced_variables
      files = SOURCE_GLOBS.flat_map { |glob| Dir.glob(Application.root.join(glob).to_s) }

      files
        .select { |file| File.file?(file) }
        .reject { |file| EXCLUDED_FILES.include?(Pathname.new(file).relative_path_from(Application.root).to_s) }
        .flat_map { |file| File.read(file).scan(ENV_REFERENCE).flatten }
        .uniq
        .sort
    end

    # name => the "# ==" section heading it is listed under
    def documented_variables
      @documented_variables ||= begin
        section = nil

        Application.paths.config.join(".env.example").each_line.with_object({}) do |line, variables|
          section = line.split(":").first if line.start_with?("# ==")
          name = line[ENTRY, 1]
          variables[name] = section if name
        end
      end
    end
  end
end

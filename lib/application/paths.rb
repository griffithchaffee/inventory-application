# frozen_string_literal: true

module Application
  # Named directories: every top-level directory of the root plus every
  # directory directly under app/ (Application.paths.views, .config, ...).
  # Built once, on first access: directories created later are not listed.
  class Paths
    attr_reader(:root)

    def initialize(root:)
      self.root = Pathname.new(root)
      self.directories = build_directories.freeze
      directories.each { |name, path| define_singleton_method(name) { path } }
    end

    def names
      directories.keys
    end

    def fetch(name)
      directories.fetch(name.to_sym) do
        raise(
          KeyError,
          "#{self.class}: no directory named #{name.inspect}; known: #{names.sort.inspect}"
        )
      end
    end

    def method_missing(name, *args)
      return super unless args.empty? && !name.end_with?("=", "?", "!")

      fetch(name)
    end

    def respond_to_missing?(name, include_private = false)
      directories.key?(name.to_sym) || super
    end

    private

    attr_writer(:root)
    attr_accessor(:directories)

    def build_directories
      found = {root: root}
      add_children(found, root)
      add_children(found, root.join("app")) if root.join("app").directory?
      found
    end

    def add_children(found, parent)
      parent.children.select(&:directory?).sort.each do |path|
        name = path.basename.to_s
        next if name.start_with?(".")

        key = name.to_sym
        if found.key?(key) && found[key] != path
          raise(
            ArgumentError,
            "#{self.class}: directory name #{name.inspect} is ambiguous (#{found[key]} and #{path})"
          )
        end

        found[key] = path
      end
    end
  end
end

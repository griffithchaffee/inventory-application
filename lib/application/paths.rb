# frozen_string_literal: true

module Application
  # Named directories: every top-level directory of the root plus every
  # directory directly under app/ (Application.paths.views, .config, ...).
  class Paths
    attr_reader :root

    def initialize(root:)
      @root = Pathname.new(root)
      @directories = build_directories.freeze
      @directories.each { |name, path| define_singleton_method(name) { path } }
    end

    def names = @directories.keys

    def fetch(name)
      @directories.fetch(name.to_sym) do
        raise KeyError, "#{self.class}: no directory named #{name.inspect}; known: #{names.sort.inspect}"
      end
    end

    def method_missing(name, *args)
      return super unless args.empty? && !name.end_with?("=", "?", "!")

      fetch(name)
    end

    def respond_to_missing?(name, include_private = false) = @directories.key?(name.to_sym) || super

    private

    def build_directories
      directories = {root: root}
      add_children(directories, root)
      add_children(directories, root.join("app"))
      directories
    end

    def add_children(directories, parent)
      parent.children.select(&:directory?).sort.each do |path|
        name = path.basename.to_s
        next if name.start_with?(".")

        key = name.to_sym
        if directories.key?(key) && directories[key] != path
          raise(
            ArgumentError,
            "#{self.class}: directory name #{name.inspect} is ambiguous (#{directories[key]} and #{path})"
          )
        end

        directories[key] = path
      end
    end
  end
end

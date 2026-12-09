# frozen_string_literal: true

module Application
  # Named directories: every top-level directory of the root plus every
  # directory directly under app/ (Application.paths.views, .config, ...).
  # Built once, on first access: directories created later are not listed.
  class Path
    attr_accessor(:root) #: Pathname
    # untyped: ActiveSupport::OrderedOptions of directory name => Path
    attr_accessor(:tree) #: untyped

    # Each child directory of root becomes a Path reachable by name.
    #
    #   paths = Path.new(root: "/srv/app", only: %w[app config])
    #   paths.config               # => Path for /srv/app/config
    #   paths.config.join("x.yml") # => Pathname /srv/app/config/x.yml
    #   paths.db                   # NoMethodError: not in only:
    #
    # @rbs root: Pathname | String
    # @rbs only: Array[String] -- child directory names to keep; empty keeps every directory
    # @rbs return: void
    def initialize(root:, only: [])
      self.root = Pathname.new(root)
      self.tree = ActiveSupport::OrderedOptions.new
      self.root.children.each do |child|
        child_name = child.basename.to_s
        next if !child.directory?
        next if only.present? && !only.include?(child_name)

        tree[child_name] = self.class.new(root: child)
      end
    end

    # @rbs *parts: String | Pathname
    # @rbs return: Pathname
    def join(*parts)
      root.join(*parts)
    end

    # @rbs name: Symbol
    # @rbs *args: untyped
    # @rbs return: untyped
    def method_missing(name, *args)
      return tree[name] if args.empty? && tree.key?(name)

      super
    end

    # @rbs name: Symbol | String
    # @rbs include_private: bool
    # @rbs return: bool
    def respond_to_missing?(name, include_private = false)
      tree.key?(name) || super
    end

    # @rbs return: Array[Symbol]
    def instance_variables_to_inspect
      [:@root]
    end
  end
end

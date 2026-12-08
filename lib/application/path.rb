# frozen_string_literal: true

module Application
  # Named directories: every top-level directory of the root plus every
  # directory directly under app/ (Application.paths.views, .config, ...).
  # Built once, on first access: directories created later are not listed.
  class Path
    attr_reader(:root, :tree)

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

    def join(...)
      root.join(...)
    end

    def method_missing(name, *args)
      return tree[name] if args.empty? && tree.key?(name)

      super
    end

    def respond_to_missing?(name, include_private = false)
      tree.key?(name) || super
    end

    def instance_variables_to_inspect
      [:@root]
    end

    private

    attr_writer(:root, :tree)
  end
end

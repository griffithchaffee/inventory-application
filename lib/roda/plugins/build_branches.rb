# frozen_string_literal: true

class Roda
  module RodaPlugins
    # build_branch("/api/v1/accounts") { |r| ... } expands a multi-segment path
    # into nested hash_branch calls. Intermediate segments dispatch to the next
    # level with r.hash_branches; existing intermediate branches are kept.
    module BuildBranches
      SEPARATOR = "/"

      module ClassMethods
        def build_branch(path, &block)
          raise ArgumentError, "build_branch(#{path.inspect}) requires a block" unless block

          segments = path.to_s.split(SEPARATOR).reject(&:empty?)
          raise ArgumentError, "build_branch(#{path.inspect}): path has no segments" if segments.empty?

          *parents, leaf = segments
          namespace = +""
          parents.each do |segment|
            unless hash_branches.dig(namespace, "#{SEPARATOR}#{segment}")
              hash_branch(namespace.dup, segment) { |r| r.hash_branches }
            end

            namespace << SEPARATOR << segment
          end

          hash_branch(namespace.dup, leaf, &block)
        end
      end

      class << self
        def load_dependencies(app)
          app.plugin(:hash_branches)
        end
      end
    end

    register_plugin(:build_branches, BuildBranches)
  end
end

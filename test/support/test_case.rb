# frozen_string_literal: true

require("tmpdir")

module Application
  # Base class for every test. Each test runs inside one transaction per
  # connected database, all rolled back.
  class TestCase < Minitest::Test
    make_my_diffs_pretty!

    # @rbs return: untyped -- Minitest's result for this test
    def run
      result = nil
      within_rollback(ActiveRecord::Base.connection_handler.connection_pool_list(:all)) { result = super }
      result
    end

    # Temporarily replaces `name` on one object (Minitest 6 has no #stub); the original method (or
    # its absence) is restored afterwards, even if the block raises.
    #
    #   with_singleton_method(Application.database, :available?, -> { false }) { get("/health") }
    #   with_singleton_method(pool, :with_connection, -> (*) { raise(PG::Error) }) { ... }
    #
    # @rbs object: untyped
    # @rbs name: Symbol
    # @rbs implementation: Proc -- receives the call's arguments
    # @rbs &block: () -> void
    # @rbs return: void
    def with_singleton_method(object, name, implementation)
      singleton = object.singleton_class
      original = singleton.instance_method(name) if singleton.method_defined?(name, false)
      object.define_singleton_method(name, &implementation)
      yield
    ensure
      if original
        singleton.define_method(name, original)
      else
        singleton.remove_method(name)
      end
    end

    # Temporarily overrides Application.config values; each key must already be set.
    #
    #   with_config(cache_views: true) { ... }
    #   with_config(missing_key: 1) { ... }  # KeyError: key not found: :missing_key
    #
    # @rbs **overrides: untyped
    # @rbs &block: () -> void
    # @rbs return: void
    def with_config(**overrides)
      previous = overrides.keys.to_h { |key| [key, Application.config.fetch(key)] }
      overrides.each { |key, value| Application.config[key] = value }
      yield
    ensure
      previous&.each { |key, value| Application.config[key] = value }
    end

    # Temporarily sets (or, with nil, unsets) ENV variables, restoring the previous values.
    #
    #   with_env(APP_LOG_LEVEL: "debug", DATABASE_URL: nil) { ... }
    #
    # @rbs **overrides: String?
    # @rbs &block: () -> void
    # @rbs return: void
    def with_env(**overrides)
      previous = overrides.keys.to_h { |key| [key.to_s, ENV[key.to_s]] }
      overrides.each { |key, value| ENV[key.to_s] = value }
      yield
    ensure
      previous&.each { |key, value| ENV[key] = value }
    end

    # Yields a Pathname to a temporary directory that is removed afterwards.
    #
    # @rbs &block: (Pathname directory) -> void
    # @rbs return: void
    def in_tmpdir
      Dir.mktmpdir { |directory| yield(Pathname.new(directory)) }
    end

    # Nests a rolled-back transaction per pool around the block.
    #
    # @rbs pools: Array[untyped] -- ActiveRecord::ConnectionAdapters::ConnectionPool values
    # @rbs &block: () -> void
    # @rbs return: void
    def within_rollback(pools, &block)
      return yield if pools.empty?

      pools.first.lease_connection.transaction do
        within_rollback(pools.drop(1), &block)
        raise(ActiveRecord::Rollback)
      end
    end
  end
end

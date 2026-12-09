# frozen_string_literal: true

# Strict lookups that fail loudly with the key path and the candidates.
# (lib/ruby/ reopens core classes, which Steep's inline mode cannot check: these
# @rbs comments document the types without being verified.)
class Hash
  # Like #dig, but raises KeyError naming the full path and the keys present
  # at the level where the lookup failed.
  #
  #   config = {"test" => {"primary" => {"host" => "localhost"}}}
  #   config.dig!("test", "primary", "host")  # => "localhost"
  #   config.dig!("test", "analytics", "host")
  #   # KeyError: Hash#dig!: missing ["test", "analytics"]; keys at that level: ["primary"]
  #   config.dig!("test", "primary", "host", "x")
  #   # KeyError: ... keys at that level: (String is not a Hash)
  #
  # @rbs *keys: untyped -- one key per nesting level, at least one
  # @rbs return: untyped -- the value at the end of the path (any type, may be nil)
  def dig!(*keys)
    raise(ArgumentError, "Hash#dig!: pass at least one key") if keys.empty?

    keys.each_with_index.reduce(self) do |node, (key, index)|
      unless node.respond_to?(:key?) && node.key?(key)
        available = node.respond_to?(:keys) ? node.keys.inspect : "(#{node.class} is not a Hash)"
        raise(
          KeyError.new(
            "Hash#dig!: missing #{keys[0..index].inspect}; keys at that level: #{available}",
            receiver: node,
            key: key
          )
        )
      end

      node[key]
    end
  end

  # Like #fetch, but also raises when the value is nil.
  #
  #   {"a" => 1, "b" => nil}.fetch!("a")  # => 1
  #   {"a" => 1, "b" => nil}.fetch!("b")  # KeyError: Hash#fetch!: "b" is nil
  #   {"a" => 1, "b" => nil}.fetch!("c")  # KeyError: Hash#fetch!: missing "c"; keys: ["a", "b"]
  #
  # @rbs key: untyped
  # @rbs return: untyped -- never nil
  def fetch!(key)
    value = fetch(key) {
      raise(KeyError.new("Hash#fetch!: missing #{key.inspect}; keys: #{keys.inspect}", receiver: self, key: key))
    }
    raise(KeyError.new("Hash#fetch!: #{key.inspect} is nil", receiver: self, key: key)) if value.nil?

    value
  end
end

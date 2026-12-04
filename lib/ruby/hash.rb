# frozen_string_literal: true

# Strict lookups that fail loudly with the key path and the candidates.
class Hash
  # Like #dig, but raises KeyError naming the full path and the keys present
  # at the level where the lookup failed.
  def dig!(*keys)
    raise ArgumentError, "Hash#dig!: pass at least one key" if keys.empty?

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
  def fetch!(key)
    value = fetch(key) {
      raise KeyError.new("Hash#fetch!: missing #{key.inspect}; keys: #{keys.inspect}", receiver: self, key: key)
    }
    raise KeyError.new("Hash#fetch!: #{key.inspect} is nil", receiver: self, key: key) if value.nil?

    value
  end
end

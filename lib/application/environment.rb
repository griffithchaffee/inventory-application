# frozen_string_literal: true

module Application
  # The runtime environment, from a closed list. Anything else raises at boot.
  class Environment
    NAMES = %w[test development production].freeze

    attr_reader :name

    def initialize(name:)
      @name = name.to_s
      return if NAMES.include?(@name)

      raise(
        ArgumentError,
        "#{self.class}: unknown environment #{@name.inspect} (APP_ENV); expected one of #{NAMES.inspect}"
      )
    end

    NAMES.each do |candidate|
      define_method(:"#{candidate}?") { name == candidate }
    end

    def to_s = name

    def to_sym = name.to_sym

    def ==(other) = other.to_s == name
  end
end

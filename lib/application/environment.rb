# frozen_string_literal: true

module Application
  # The runtime environment, from a closed list. Anything else raises at boot.
  class Environment
    NAMES = %w[test development production].freeze

    attr_accessor(:name)

    # name: one of NAMES
    def initialize(name:)
      self.name = name.to_s
      return if NAMES.include?(self.name)

      raise(
        ArgumentError,
        "#{self.class}: unknown environment #{self.name.inspect} (APP_ENV); expected one of #{NAMES.inspect}"
      )
    end

    def test?
      name == "test"
    end

    def development?
      name == "development"
    end

    def production?
      name == "production"
    end

    def to_s
      name
    end

    def to_sym
      name.to_sym
    end

    # Equal to another Environment or to its name as a String or Symbol.
    #
    #   Application.env == :test    # => true in test
    #   Application.env == "test"   # => true in test
    def ==(other)
      other.to_s == name
    end
  end
end

# frozen_string_literal: true

module Application
  # The runtime environment, from a closed list. Anything else raises at boot.
  class Environment
    NAMES = %w[test development production].freeze #: Array[String]

    attr_accessor(:name) #: String

    # @rbs name: String | Symbol -- one of NAMES
    # @rbs return: void
    def initialize(name:)
      self.name = name.to_s
      return if NAMES.include?(self.name)

      raise(
        ArgumentError,
        "#{self.class}: unknown environment #{self.name.inspect} (APP_ENV); expected one of #{NAMES.inspect}"
      )
    end

    # @rbs return: bool
    def test?
      name == "test"
    end

    # @rbs return: bool
    def development?
      name == "development"
    end

    # @rbs return: bool
    def production?
      name == "production"
    end

    # @rbs return: String
    def to_s
      name
    end

    # @rbs return: Symbol
    def to_sym
      name.to_sym
    end

    # Equal to another Environment or to its name as a String or Symbol.
    #
    #   Application.env == :test    # => true in test
    #   Application.env == "test"   # => true in test
    #
    # @rbs other: untyped
    # @rbs return: bool
    def ==(other)
      other.to_s == name
    end
  end
end

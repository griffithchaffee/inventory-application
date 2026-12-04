# frozen_string_literal: true

require "yaml"

module Application
  # Semantic version stored in config/version.yml. Immutable: `increment`
  # returns a new Version; `write!` persists it.
  class Version
    PARTS = %i[major minor patch].freeze

    attr_reader :major, :minor, :patch, :path

    def initialize(major:, minor:, patch:, path: nil)
      @major = major
      @minor = minor
      @patch = patch
      @path = path
      freeze
    end

    def increment(major: false, minor: false, patch: false)
      if major
        self.class.new(major: self.major + 1, minor: 0, patch: 0, path: path)
      elsif minor
        self.class.new(major: self.major, minor: self.minor + 1, patch: 0, path: path)
      elsif patch
        self.class.new(major: self.major, minor: self.minor, patch: self.patch + 1, path: path)
      else
        raise ArgumentError, "#{self.class}#increment: pass one of major:, minor:, or patch: true"
      end
    end

    def write!(path: self.path)
      raise ArgumentError, "#{self.class}#write!: no path given" if path.nil?

      File.write(path.to_s, YAML.dump(to_h.transform_keys(&:to_s)))
      self
    end

    def to_h = {major: major, minor: minor, patch: patch}

    def to_s = "#{major}.#{minor}.#{patch}"

    def ==(other) = other.is_a?(Version) && to_h == other.to_h

   class << self
     def load(path:)
        data = YAML.safe_load_file(path.to_s)
        raise ArgumentError, "#{self}: #{path} must contain a mapping with #{PARTS.inspect}" unless data.is_a?(Hash)

        parts = PARTS.to_h do |part|
          value = data.fetch(part.to_s) { raise KeyError, "#{self}: #{path} is missing #{part.inspect} (keys: #{data.keys.inspect})" }
          [part, Integer(value)]
        end
        new(**parts, path: path)
      end
    end

  end
end

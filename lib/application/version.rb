# frozen_string_literal: true

require("yaml")

module Application
  # Semantic version stored in config/version.yml (major, minor, patch).
  class Version
    PARTS = %i[major minor patch].freeze

    attr_accessor(:major, :minor, :patch, :path)

    def initialize(path:)
      self.path = path
      load!
    end

    # increment!(minor: true)   # 1.2.3 => 1.3.0 (lower parts reset to 0)
    # increment!(patch: 7)      # 1.2.3 => 1.2.7 (integers set the part)
    # increment!(minor: false)  # 1.2.3 => 1.2.3 (false and nil leave the part alone)
    def increment!(**params)
      unknown = params.keys - PARTS
      if unknown.any?
        raise(
          ArgumentError,
          "#{self.class}: unknown version parts #{unknown.inspect}; expected #{PARTS.inspect}"
        )
      end

      reset = false
      PARTS.each do |part|
        case params[part]
        when true
          send("#{part}=", send(part) + 1)
          reset = true
        when Integer
          send("#{part}=", params[part])
        when false, nil
          send("#{part}=", 0) if reset
        else
          raise(
            ArgumentError,
            "#{self.class}: #{part} must be true, false, nil or an Integer, got #{params[part].inspect}"
          )
        end
      end

      self
    end

    def write!(path: self.path())
      File.write(path.to_s, YAML.dump(to_h.transform_keys(&:to_s)))
      self
    end

    def to_h
      PARTS.to_h { |part| [part, send(part)] }
    end

    def to_s
      PARTS.map { |part| send(part) }.join(".")
    end

    def ==(other_version)
      if other_version.is_a?(Hash)
        to_h.all? { |part, value| other_version[part] == value }
      else
        other_version.to_s == to_s
      end
    end

    def load!(path: self.path())
      parts = YAML.safe_load_file(path.to_s).transform_keys(&:to_sym)

      if (PARTS - parts.keys).any?
        raise(
          ArgumentError,
          "#{self.class}: #{path} should contain all version parts (#{PARTS.join(",")})"
        )
      end

      PARTS.each do |part|
        send("#{part}=", Integer(parts.fetch(part)))
      end

      self
    end
  end
end

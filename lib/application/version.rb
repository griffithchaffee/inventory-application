# frozen_string_literal: true

require "yaml"

module Application
  class Version
    PARTS = %i[major minor patch].freeze

    attr_reader :major, :minor, :patch, :path

    def initialize(path:)
      self.path = path
      load!
    end

    def increment!(**params)
      PARTS.each do |part|
        if params[part] == true
          send("#{part}=", send(part).to_i + 1)
        else
          send("#{part}=", params[part].to_i)
        end
      end
    end

    def write!(path: path)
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
        to_h.all? { |k, v| other_version[k] == v }
      else
        other_version == to_s
      end
    end

    def load!(path: path)
      parts = YAML.safe_load_file(path.to_s)

      if (PARTS - parts.keys).size != 0
        raise(
          ArgumentError,
          "#{self}: #{path} should contain all version parts (#{PARTS.join(",")})"
        )
      end

      parts.each do |key, value|
        send("#{key}=", value)
      end

      self
    end

  end
end

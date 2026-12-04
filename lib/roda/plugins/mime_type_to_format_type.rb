# frozen_string_literal: true

class Roda
  module RodaPlugins
    # Resolves the response format for a request.
    #
    # - A known extension on the path (/users.json) is stripped from PATH_INFO
    #   before routing and wins over the Accept header.
    # - Otherwise the Accept header is negotiated (q-values honoured); a missing
    #   header means "*/*".
    # - r.ensure_format_type! halts with 406 when nothing maps to a format.
    #
    # Options:
    #   mime_type_to_format_type: {"text/html" => :html, ...}
    #   extension_to_mime_type:   {"html" => "text/html", ...}
    #   format_class: ->(format_type) { FormatClass }   # builds format_instance
    #   view_class:   ->(format_type) { ViewClass }     # builds view_instance
    module MimeTypeToFormatType
      ENV_FORMAT_TYPE = "roda.format_type"
      ANY = "*/*"
      NOT_ACCEPTABLE_TYPE = "text/plain; charset=utf-8"
      NOT_ACCEPTABLE_BODY = "Not Acceptable"

      module RequestMethods
        attr_reader(:path_extension)

        def initialize(scope, env)
          path = env["PATH_INFO"]
          if path && (match = scope.class.opts[:path_extension_regexp].match(path))
            @path_extension = match[1]
            env["PATH_INFO"] = match.pre_match.empty? ? "/" : match.pre_match
          end

          super
        end

        def mime_type
          @mime_type ||= if path_extension
            roda_class.opts[:extension_to_mime_type].fetch(path_extension)
          else
            negotiated_mime_type
          end
        end

        # :html, :json, ... or nil when the request cannot be served.
        def format_type
          return @format_type if defined?(@format_type)

          @format_type = env[ENV_FORMAT_TYPE] = roda_class.opts[:mime_type_to_format_type][mime_type]
        end

        def format_type!
          format_type ||
            raise(
              KeyError,
              "#{self.class}: no format type for #{mime_type.inspect}; known: #{roda_class.opts[:mime_type_to_format_type].keys.inspect}"
            )
        end

        def ensure_format_type!
          return if format_type

          response.status = 406
          response["content-type"] = NOT_ACCEPTABLE_TYPE
          response.write(NOT_ACCEPTABLE_BODY)
          halt
        end

        def format_instance
          @format_instance ||= roda_class.opts[:format_class].call(format_type!).new(request: self)
        end

        def view_instance
          @view_instance ||= roda_class.opts[:view_class].call(format_type!).new(request: self)
        end

        def path_with_format_extension(path = self.path(), format_type: format_type!)
          extension = roda_class.opts[:format_type_to_extension].fetch(format_type) do
            raise(
              KeyError,
              "#{self.class}: no extension for format #{format_type.inspect}; known: #{roda_class.opts[:format_type_to_extension].keys.inspect}"
            )
          end

          "#{path}.#{extension}"
        end

        private

        def negotiated_mime_type
          accepted = accepted_mime_types
          known = roda_class.opts[:mime_type_to_format_type]
          accepted.find { |candidate| known.key?(candidate) } || accepted.first || ANY
        end

        # Accept header entries ordered by q-value (stable), q=0 removed.
        def accepted_mime_types
          header = env["HTTP_ACCEPT"].to_s.strip
          return [ANY] if header.empty?

          entries = header.split(",").filter_map.with_index do |entry, index|
            type, *parameters = entry.split(";").map(&:strip)
            next if type.nil? || type.empty?

            quality = parameters
              .filter_map { |parameter| parameter.delete_prefix("q=").to_f if parameter.start_with?("q=") }
              .first ||
              1.0
            [type.downcase, quality, index] if quality.positive?
          end

          entries.sort_by { |_type, quality, index| [-quality, index] }.map(&:first)
        end
      end

      class << self
        def configure(app, mime_type_to_format_type:, extension_to_mime_type:, format_class:, view_class:)
          extension_to_mime_type.each do |extension, mime_type|
            next if mime_type_to_format_type.key?(mime_type)

            raise(
              ArgumentError,
              "#{self}: extension #{extension.inspect} maps to #{mime_type.inspect}, which has no format type"
            )
          end

          format_type_to_extension = extension_to_mime_type.to_h { |extension, mime_type|
            [mime_type_to_format_type.fetch(mime_type), extension]
          }
          extensions = extension_to_mime_type.keys.map { |extension| Regexp.escape(extension) }.join("|")

          app.opts[:mime_type_to_format_type] = mime_type_to_format_type.dup.freeze
          app.opts[:extension_to_mime_type] = extension_to_mime_type.dup.freeze
          app.opts[:format_type_to_extension] = format_type_to_extension.freeze
          app.opts[:path_extension_regexp] = /\.(#{extensions})\z/
          app.opts[:format_class] = format_class
          app.opts[:view_class] = view_class
        end
      end
    end

    register_plugin(:mime_type_to_format_type, MimeTypeToFormatType)
  end
end

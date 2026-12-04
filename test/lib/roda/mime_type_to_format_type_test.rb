# frozen_string_literal: true

module Application
  class MimeTypeToFormatTypeTest < TestCase
    include(Rack::Test::Methods)

    def app
      @app ||= Class
        .new(Roda) do
          plugin(
            :mime_type_to_format_type,
            mime_type_to_format_type: {"*/*" => :html, "text/html" => :html, "application/json" => :json},
            extension_to_mime_type: {"html" => "text/html", "json" => "application/json"},
            format_class: -> (_format_type) { Struct.new(:request, keyword_init: true) },
            view_class: -> (_format_type) { Struct.new(:request, keyword_init: true) }
          )
          route do |r|
            r.ensure_format_type!
            "#{r.path} #{r.format_type} #{r.path_with_format_extension(format_type: :json)}"
          end
        end
        .app
    end

    def test_extension_wins_and_is_stripped
      get("/items.json", {}, {"HTTP_ACCEPT" => "text/html"})

      assert_equal("/items json /items.json", last_response.body)
    end

    def test_accept_header_negotiated_by_quality
      get("/items", {}, {"HTTP_ACCEPT" => "text/html;q=0.5, application/json"})

      assert_equal("/items json /items.json", last_response.body)
    end

    def test_missing_accept_header_is_any
      get("/items")

      assert_equal("/items html /items.json", last_response.body)
    end

    def test_unknown_type_is_not_acceptable
      get("/items", {}, {"HTTP_ACCEPT" => "image/png"})

      assert_equal(406, last_response.status)
    end

    def test_extension_without_format_type_raises
      assert_raises(ArgumentError) do
        Class.new(Roda) do
          plugin(
            :mime_type_to_format_type,
            mime_type_to_format_type: {},
            extension_to_mime_type: {"html" => "text/html"},
            format_class: nil,
            view_class: nil
          )
        end
      end
    end
  end
end

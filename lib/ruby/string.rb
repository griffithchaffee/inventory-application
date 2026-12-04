# frozen_string_literal: true

class String
  SLUGIFY_SEPARATOR = /[^a-z0-9]+/
  SLUGIFY_EDGES = /\A-+|-+\z/

  # "Hello, World!" => "hello-world". ASCII only; other characters become dashes.
  def slugify
    downcase.gsub(SLUGIFY_SEPARATOR, "-").gsub(SLUGIFY_EDGES, "")
  end
end

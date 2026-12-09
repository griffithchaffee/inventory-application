# frozen_string_literal: true

class String
  SLUGIFY_SEPARATOR = /[^a-z0-9]+/
  SLUGIFY_EDGES = /\A-+|-+\z/

  # Lowercase ASCII words joined by single dashes; every other character is a separator.
  #
  #   "Hello, World!".slugify    # => "hello-world"
  #   "  Café au lait ".slugify  # => "caf-au-lait" (non-ASCII letters are separators too)
  #
  # @rbs return: String
  def slugify
    downcase.gsub(SLUGIFY_SEPARATOR, "-").gsub(SLUGIFY_EDGES, "")
  end
end

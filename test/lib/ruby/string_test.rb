# frozen_string_literal: true

module Application
  class StringTest < TestCase
    def test_slugify
      assert_equal("hello-world", "Hello, World!".slugify)
      assert_equal("a-b", "--a__b--".slugify)
      assert_equal("caf", "Café".slugify)
    end
  end
end

# frozen_string_literal: true

module Application
  class HashTest < TestCase
    def test_dig_bang
      hash = {a: {b: {c: 1}}}

      assert_equal(1, hash.dig!(:a, :b, :c))
      error = assert_raises(KeyError) { hash.dig!(:a, :x) }
      assert_includes(error.message, "[:a, :x]")
      assert_raises(KeyError) { hash.dig!(:a, :b, :c, :d) }
      assert_raises(ArgumentError) { hash.dig! }
    end

    def test_fetch_bang
      assert_equal(1, {a: 1}.fetch!(:a))
      assert_raises(KeyError) { {a: 1}.fetch!(:b) }
      assert_raises(KeyError) { {a: nil}.fetch!(:a) }
    end
  end
end

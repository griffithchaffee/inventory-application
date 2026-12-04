# frozen_string_literal: true

module Application
  # Fails when a file under app/<layer>/ does not define the constant its path implies.
  class ZeitwerkTest < TestCase
    def test_eager_load_all_layers
      Application.loader.eager_load(force: true)
    end
  end
end

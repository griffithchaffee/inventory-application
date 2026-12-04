# frozen_string_literal: true

# Loads the lib/gems/ files in dependency order. Add each new gem file here,
# after anything it needs.

# First, so every later file and Application.config see the .env values.
require_relative("dotenv")

require_relative("active_support")

# Needs ActiveSupport.
require_relative("active_record")

# Needs ActiveSupport inflections (String#camelize); eager loads app/, which
# may define ActiveRecord models.
require_relative("zeitwerk")

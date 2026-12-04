# frozen_string_literal: true

# Skipped in production, where the gem is not bundled. Application.dotenv_files
# documents the precedence.
Dotenv.load(*Application.dotenv_files) unless Application.env.production?

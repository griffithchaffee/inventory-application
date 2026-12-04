# frozen_string_literal: true

module Application
  # Loads db/schema.rb into the test database when it is behind the migrations.
  module TestDatabase
    class << self
      def prepare!
        Application.database.configure_tasks!
        Application.database.load_schema! if Application.database.needs_migration?
      rescue ActiveRecord::NoDatabaseError
        abort("The test database does not exist. Run `APP_ENV=test bin/db create` (or bin/setup).")
      end
    end
  end
end

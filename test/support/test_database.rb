# frozen_string_literal: true

module Application
  # Loads each database's schema (db/schemas/<identifier>.rb) into the test databases when the
  # file changed since it was last loaded.
  module TestDatabase
    # Aborts with setup instructions when a test database does not exist.
    def self.prepare!
      database = Application.database
      database.names.each { |name| database.load_schema!(name) unless database.schema_up_to_date?(name) }
    rescue ActiveRecord::NoDatabaseError
      abort("A test database does not exist. Run `APP_ENV=test bin/db prepare inventory` (or bin/setup).")
    end
  end
end

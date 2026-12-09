# frozen_string_literal: true

module Application
  # Loads each database's schema into the test databases when it is behind the
  # migrations.
  module TestDatabase
    # Aborts with setup instructions when a test database does not exist.
    #
    # @rbs return: void
    def self.prepare!
      database = Application.database
      database.names.each { |name| database.load_schema!(name) if database.needs_migration?(name) }
    rescue ActiveRecord::NoDatabaseError
      abort("A test database does not exist. Run `APP_ENV=test bin/db create` (or bin/setup).")
    end
  end
end

# frozen_string_literal: true

ENV["APP_ENV"] = "test"

require("simplecov")

SimpleCov.start do
  root(File.expand_path("..", __dir__))
  coverage_dir("test/coverage")
  enable_coverage(:branch)
  skip("/test/")
  skip("/config/")
  group("App", "app")
  group("Lib", "lib")
end

require_relative("../config/boot")
require("minitest/autorun")
require("rack/test")

Application::Router.freeze unless Application::Router.frozen?
ActiveRecord::Migration.verbose = false

require_relative("support/test_database")
require_relative("support/test_case")
require_relative("support/request_test_case")

Application::TestDatabase.prepare!

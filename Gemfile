# frozen_string_literal: true

source("https://rubygems.org")

ruby(file: ".ruby-version")

gem("activerecord", "~> 8.1")
gem("activesupport", "~> 8.1", require: false)
gem("logger")
gem("pg")
gem("puma")
gem("roda")
gem("zeitwerk")

group(:development, :test) do
  gem("dotenv")
  gem("irb", require: false)
  gem("firefly_server")
  gem("pry")
  gem("rubocop", require: false)
  gem("steep", "~> 2.1", require: false)
end

group(:development) do
  gem("rerun", require: false)
end

group(:test) do
  gem("minitest")
  gem("rack-test")
  gem("simplecov", require: false)
end

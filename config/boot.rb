# frozen_string_literal: true

# The only entry point that boots the app. config.ru, bin/console, bin/db and
# test/test_helper.rb require this file; nothing else does.
require("bundler/setup")

require_relative("../lib/application")

Bundler.require(:default, Application.env.to_s)
Application.boot!

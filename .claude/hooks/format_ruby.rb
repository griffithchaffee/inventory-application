#!/usr/bin/env ruby
# frozen_string_literal: true

# Claude Code PostToolUse hook (Edit|Write): formats the Ruby file just written with
# `rubyfmt -i` and then `bin/parens --fix`. Reads the hook payload as JSON on stdin.
# Non-Ruby files are skipped. Failures are reported to Claude but never block the edit.
require("json")

RUBY_NAMES = %w[Gemfile Rakefile config.ru].freeze
RUBY_EXTENSIONS = %w[.rb .ru .rake].freeze
RUBY_SHEBANG = /\A#!.*\bruby\b/

def ruby_file?(path)
  return false unless File.file?(path)
  return true if RUBY_EXTENSIONS.include?(File.extname(path)) || RUBY_NAMES.include?(File.basename(path))

  File.extname(path).empty? && File.open(path, &:gets).to_s.match?(RUBY_SHEBANG)
end

payload = JSON.parse($stdin.read)
path = payload.dig("tool_input", "file_path") || payload.dig("tool_response", "filePath")
exit(0) unless path && ruby_file?(path)

root = ENV.fetch("CLAUDE_PROJECT_DIR") { File.expand_path("../..", __dir__) }
exit(0) unless File.expand_path(path).start_with?("#{root}/")

errors = []
[["rubyfmt", "-i", path], [File.join(root, "bin/parens"), "--fix", path]].each do |command|
  output = IO.popen(command, chdir: root, err: [:child, :out], &:read)
  errors << "#{command.first(2).join(" ")} failed:\n#{output}" unless $?.success?
end

if errors.any?
  $stderr.puts(errors.join("\n"))
  exit(2)
end

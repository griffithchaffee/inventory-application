# frozen_string_literal: true

# Steep type checks the `# @rbs` / `#:` comments written in the Ruby files themselves
# (inline mode: no .rbs files). bin/check runs `bundle exec steep check`.
# See docs/decisions/0008-inline-type-annotations.md and "Types" in docs/conventions.md.
D = Steep::Diagnostic

# Every directory with our own classes: lib/, app/, the Ruby scripts in bin/ (named explicitly:
# they have no .rb extension) and the test base classes. Test files themselves are not typed.
target(:application) do
  check("lib", "app", "test/support", inline: true)
  check("bin/db", "bin/routes", inline: true)
  # Reopens core Hash/String; inline mode cannot redeclare core classes. Documented with comments only.
  ignore("lib/ruby", inline: true)
  # Includes Rack::Test::Methods, which has no signature (an unknown mixin is an error, not a warning).
  ignore("test/support/request_test_case.rb", inline: true)

  library("erb", "json", "logger", "minitest", "pathname", "securerandom", "tmpdir", "yaml")

  # Only our own annotated methods are checked. Gems (Roda, ActiveRecord, Zeitwerk...) have no
  # signatures here, so calls into them, and unknown constants, are not reported. Trade-off: a
  # misspelled call to one of our own methods is not reported either (decision 0008).
  configure_code_diagnostics(
    D::Ruby.default.merge(
      D::Ruby::NoMethod => nil,
      D::Ruby::UnknownConstant => nil,
      D::Ruby::UnknownInstanceVariable => nil,
      D::Ruby::FallbackAny => nil
    )
  )
end

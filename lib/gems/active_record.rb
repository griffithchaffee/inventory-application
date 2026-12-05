# frozen_string_literal: true

# The gem is named activerecord but its entry point is active_record, so
# Bundler.require cannot load it.
require("active_record")

# Before Zeitwerk eager loads app/: models resolve their databases
# (connects_to) when their class body runs.
Application.database.configure!

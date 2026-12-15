# frozen_string_literal: true

# Seed data for the inventory database. Run with `bin/db seed inventory`; must be idempotent.

# A development organization, served at http://acme.localhost:9292.
Application::Models::Organization.find_or_create_by!(subdomain: "acme") { |organization| organization.name = "Acme" }

# frozen_string_literal: true

# The current migration of this database. Run with `bin/db migrate inventory`, undo with
# `bin/db rollback inventory`. Once applied and deployed it is replaced by the next migration
# (`bin/db new_migration inventory`); db/example_migration.rb shows every basic operation.
class InventoryMigration < ActiveRecord::Migration[8.1]
  def change
    # Organizations are keyed by subdomain (acme => acme.<APP_DOMAIN>). Organization-owned tables
    # reference it as organization_subdomain, with ON UPDATE CASCADE so a rename follows through.
    create_table(:organizations, id: :string, primary_key: :subdomain) do |t|
      t.string(:name, null: false)
      t.timestamps

      t.check_constraint(
        "subdomain ~ '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$'",
        name: "organizations_subdomain_is_a_dns_label"
      )
    end
  end
end

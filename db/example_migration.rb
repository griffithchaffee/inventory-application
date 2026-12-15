# frozen_string_literal: true

# Reference for the basic ActiveRecord migration operations. Not a real migration: it sits
# outside db/migrate/, so bin/db never runs it (test/db/example_migration_test.rb runs it up and
# down inside a rolled-back transaction to keep it accurate). Copy what you need into
# db/migrate/<identifier>.rb.
#
# Everything inside `change` is reversed automatically on rollback, except where noted. Operations
# ActiveRecord cannot reverse go in `reversible` (or use separate `up`/`down` methods instead of
# `change`).
class ExampleMigration < ActiveRecord::Migration[8.1]
  def change
    # -- Extensions (PostgreSQL) ------------------------------------------------------------------
    enable_extension("citext") # case-insensitive text type; reversed by disable_extension

    # -- Create tables ----------------------------------------------------------------------------
    # Every table gets a bigint `id` primary key unless `id: false` (or `id: :uuid`) is given.
    create_table(:example_locations) do |t|
      t.string(:name, null: false, limit: 100)
      t.citext(:code, null: false)
      t.text(:description)
      t.boolean(:active, null: false, default: true)
      t.timestamps # created_at and updated_at, both NOT NULL
    end

    # A string primary key, as organizations use (`subdomain`).
    create_table(:example_accounts, id: :string, primary_key: :key) do |t|
      t.string(:name, null: false)
    end

    create_table(:example_items, comment: "Things kept in stock") do |t|
      t.references(:example_location, null: false, foreign_key: true, index: true) # example_location_id + FK
      t.string(:sku, null: false)
      t.string(:name, null: false)
      t.integer(:quantity, null: false, default: 0)
      t.decimal(:unit_price, precision: 10, scale: 2)
      t.float(:weight)
      t.date(:received_on)
      t.datetime(:discontinued_at)
      t.jsonb(:details, null: false, default: {})
      t.string(:tags, array: true, null: false, default: [])
      t.timestamps

      t.index(:sku, unique: true)
      t.check_constraint("quantity >= 0", name: "example_items_quantity_non_negative")
    end

    # Join table with no id: example_items_tags (example_item_id, example_tag_id; the shared
    # "example_" prefix is dropped from the second name).
    create_table(:example_tags) do |t|
      t.string(:name, null: false, index: {unique: true})
    end
    create_join_table(:example_items, :example_tags) do |t|
      t.index([:example_item_id, :example_tag_id], unique: true)
    end

    # -- Columns ----------------------------------------------------------------------------------
    add_column(:example_items, :barcode, :string)
    add_column(:example_items, :reorder_level, :integer, null: false, default: 5)
    rename_column(:example_items, :weight, :weight_kg)
    change_column_default(:example_items, :quantity, from: 0, to: 1) # from:/to: make it reversible
    change_column_null(:example_items, :barcode, true) # reversible (flips back)
    change_column_comment(:example_items, :sku, from: nil, to: "Stock keeping unit")
    remove_column(:example_items, :received_on, :date) # pass the type so rollback can re-add it

    # change_column is NOT reversible: describe both directions.
    reversible do |direction|
      direction.up { change_column(:example_items, :name, :text) }
      direction.down { change_column(:example_items, :name, :string) }
    end

    # -- Indexes ----------------------------------------------------------------------------------
    add_index(:example_items, :barcode, unique: true, where: "barcode IS NOT NULL") # partial index
    add_index(:example_items, [:example_location_id, :name], name: "index_example_items_on_location_and_name")
    rename_index(:example_items, "index_example_items_on_location_and_name", "index_example_items_on_location_name")
    remove_index(:example_items, :sku, unique: true) # options let rollback recreate it
    add_index(:example_items, "lower(sku)", unique: true, name: "index_example_items_on_lower_sku") # expression

    # -- References and foreign keys --------------------------------------------------------------
    add_reference(:example_items, :replacement, foreign_key: {to_table: :example_items}, index: true)
    add_column(:example_locations, :parent_id, :bigint)
    add_foreign_key(:example_locations, :example_locations, column: :parent_id, on_delete: :nullify)
    remove_reference(:example_items, :replacement, foreign_key: {to_table: :example_items}, index: true)
    # A string foreign key to a string primary key; renames of the key cascade.
    add_column(:example_items, :example_account_key, :string)
    add_foreign_key(
      :example_items,
      :example_accounts,
      column: :example_account_key,
      primary_key: :key,
      on_update: :cascade
    )

    # -- Check constraints ------------------------------------------------------------------------
    add_check_constraint(:example_items, "reorder_level >= 0", name: "example_items_reorder_level_non_negative")
    remove_check_constraint(:example_items, "quantity >= 0", name: "example_items_quantity_non_negative")

    # -- Change a table in one block --------------------------------------------------------------
    change_table(:example_locations, bulk: true) do |t|
      t.string(:city)
      t.index(:city)
      t.rename(:description, :notes)
    end

    # -- Rename and drop tables -------------------------------------------------------------------
    create_table(:example_scratch) { |t| t.string(:value) }
    rename_table(:example_scratch, :example_scratchpad) # also renames its id sequence and indexes
    drop_table(:example_scratchpad) { |t| t.string(:value) } # the block lets rollback recreate it

    # -- Data and raw SQL -------------------------------------------------------------------------
    # Raw SQL is not reversible: give both directions (or only `up` when there is nothing to undo).
    reversible do |direction|
      direction.up do
        execute("INSERT INTO example_locations (name, code, created_at, updated_at) VALUES ('Main', 'MAIN', now(), now())")
      end
      direction.down do
        execute("DELETE FROM example_locations WHERE code = 'MAIN'")
      end
    end
  end
end

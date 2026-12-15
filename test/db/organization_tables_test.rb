# frozen_string_literal: true

module Application
  # Every organization-owned table (one with organization_subdomain) follows the convention in
  # docs/conventions.md: NOT NULL, a foreign key to organizations.subdomain that cascades renames,
  # and every index leading with organization_subdomain.
  class OrganizationTablesTest < TestCase
    COLUMN = "organization_subdomain"

    def test_organization_owned_tables_follow_the_convention
      problems = organization_tables.flat_map { |table| problems_for(table) }

      assert_empty(problems)
    end

    def test_check_finds_a_table_that_breaks_the_convention
      connection.create_table(:organization_tables_bad) do |t|
        t.string(:organization_subdomain)
        t.string(:name)
        t.index(:name)
      end

      problems = problems_for("organization_tables_bad")

      assert_includes(problems, "organization_tables_bad.organization_subdomain allows NULL")
      assert_includes(problems, "organization_tables_bad has no foreign key on organization_subdomain cascading updates")
      assert_includes(problems, "organization_tables_bad index index_organization_tables_bad_on_name does not lead with organization_subdomain")
    end

    def organization_tables
      connection.tables.select { |table| connection.column_exists?(table, COLUMN) }
    end

    # Returns: a message per broken rule (empty when the table follows the convention)
    def problems_for(table)
      problems = []
      problems << "#{table}.#{COLUMN} allows NULL" if connection.columns(table).find { |column| column.name == COLUMN }.null
      cascading = connection.foreign_keys(table).any? do |key|
        key.column == COLUMN && key.to_table == "organizations" && key.on_update == :cascade
      end
      problems << "#{table} has no foreign key on #{COLUMN} cascading updates" unless cascading
      connection.indexes(table).each do |index|
        next if Array(index.columns).first == COLUMN

        problems << "#{table} index #{index.name} does not lead with #{COLUMN}"
      end
      problems
    end
  end
end

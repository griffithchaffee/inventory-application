# frozen_string_literal: true

module Application
  module Models
    # Uses a table created inside the test's transaction (rolled back with it) and an anonymous
    # OrganizationRecord model, so the guard is tested without a real domain table.
    class OrganizationRecordTest < TestCase
      def setup
        connection.create_table(:organization_record_widgets) do |t|
          t.string(:organization_subdomain, null: false)
          t.string(:name, null: false)
          t.index([:organization_subdomain, :name])
        end
        connection.add_foreign_key(
          :organization_record_widgets,
          :organizations,
          column: :organization_subdomain,
          primary_key: :subdomain,
          on_update: :cascade
        )
      end

      def test_queries_and_new_rows_are_scoped_to_the_current_organization
        with_organization("globex") { widget_class.create!(name: "Gear") }
        with_organization("acme") do |acme|
          widget = widget_class.create!(name: "Bolt")

          assert_equal("acme", widget.organization_subdomain)
          assert_equal(acme, widget.organization)
          assert_equal(%w[Bolt], widget_class.pluck(:name))
          assert_includes(widget_class.all.to_sql, %("organization_subdomain" = 'acme'))
        end
      end

      def test_querying_without_an_organization_raises
        error = assert_raises(OrganizationScopeError) { widget_class.count }

        assert_includes(error.message, "no current organization")
      end

      def test_loading_another_organizations_row_raises
        gear = with_organization("globex") { widget_class.create!(name: "Gear") }

        with_organization("acme") do
          error = assert_raises(OrganizationScopeError) { widget_class.unscoped.find(gear.id) }

          assert_includes(error.message,
            %(OrganizationRecordWidget: row #{gear.id} belongs to organization "globex", but the current organization is "acme"))
        end
      end

      def test_saving_another_organizations_row_raises
        gear = with_organization("globex") { widget_class.create!(name: "Gear") }

        with_organization("acme") do
          gear.name = "Changed"

          assert_raises(OrganizationScopeError) { gear.save! }
        end
      end

      def test_save_without_validation_still_assigns_the_organization
        with_organization("acme") do
          widget = widget_class.new(name: "Bolt")
          widget.save(validate: false)

          assert_equal("acme", widget.organization_subdomain)
        end
      end

      def test_destroying_another_organizations_row_raises
        gear = with_organization("globex") { widget_class.create!(name: "Gear") }
        loaded = OrganizationRecord.allow_cross_organization_queries { widget_class.find(gear.id) }

        with_organization("acme") { assert_raises(OrganizationScopeError) { loaded.destroy } }
        OrganizationRecord.allow_cross_organization_queries { assert(widget_class.exists?(gear.id)) }
      end

      def test_rows_without_the_organization_column_selected_raise
        with_organization("globex") { widget_class.create!(name: "Gear") }

        with_organization("acme") do
          error = assert_raises(OrganizationScopeError) { widget_class.unscoped.select(:name).to_a }

          assert_includes(error.message, "organization_subdomain was not selected")
          assert_equal([], widget_class.select(:name, :organization_subdomain).to_a)
        end
      end

      def test_allow_cross_organization_queries_lifts_the_scope_and_checks_for_the_block_only
        with_organization("globex") { widget_class.create!(name: "Gear") }
        with_organization("acme") { widget_class.create!(name: "Bolt") }

        names = OrganizationRecord.allow_cross_organization_queries { widget_class.order(:name).map(&:name) }

        assert_equal(%w[Bolt Gear], names)
        refute_predicate(OrganizationRecord, :cross_organization_queries?)
        assert_raises(OrganizationScopeError) { widget_class.count }
      end

      def test_renaming_an_organization_cascades_to_its_rows
        widget = with_organization("acme") { widget_class.create!(name: "Bolt") }

        Organization.find("acme").update!(subdomain: "acme-co")

        assert_equal("acme-co", with_organization("acme-co") { widget.reload.organization_subdomain })
      end

      def test_organization_reuses_current_organization_without_a_query
        with_organization("acme") do |acme|
          widget = widget_class.create!(name: "Bolt")
          widget = widget_class.find(widget.id)

          assert_same(acme, widget.organization)
        end
      end

      def test_organization_of_another_organizations_row_is_loaded
        widget = with_organization("globex") { widget_class.create!(name: "Gear") }

        organization = with_organization("acme") do
          OrganizationRecord.allow_cross_organization_queries { widget_class.find(widget.id).organization }
        end

        assert_equal("globex", organization.subdomain)
      end

      # Returns: an OrganizationRecord model for the test table
      def widget_class
        @widget_class ||= Class.new(OrganizationRecord) do
          self.table_name = "organization_record_widgets"

          def self.name
            "OrganizationRecordWidget"
          end
        end
      end
    end
  end
end

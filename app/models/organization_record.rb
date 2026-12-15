# frozen_string_literal: true

module Application
  module Models
    # Base for every model whose table has an organization_subdomain column (shared tables, one
    # organization per row). It keeps each organization's rows apart:
    # - queries are scoped to Current.organization; without one they raise (fail closed);
    # - new rows get Current.organization's subdomain;
    # - every row loaded, saved or destroyed is checked against Current.organization, so a query that escapes
    #   the scope (`unscoped`, a hand-written join, `find_by_sql`) raises instead of leaking.
    # allow_cross_organization_queries lifts all three for a block (admin reports, data migrations).
    #
    # Not covered (they build or save no records through callbacks): `pluck`, `ids`, calculations
    # (`count`, `sum`, ...), `exists?`, `update_all`, `delete_all`, `insert_all`, `update_columns`,
    # `delete`, `touch` and raw SQL on `unscoped` relations; keep those inside the default scope.
    class OrganizationRecord < ActiveRecord::Base
      self.abstract_class = true

      belongs_to(:organization, foreign_key: :organization_subdomain, inverse_of: false)

      default_scope { where(OrganizationRecord.organization_conditions(klass)) }

      # assign_organization runs again before save: save(validate: false) skips before_validation.
      before_validation(:assign_organization)
      before_save(:assign_organization)
      after_find(:verify_organization!)
      before_save(:verify_organization!)
      before_destroy(:verify_organization!)

      # The row's organization: Current.organization when it is the row's (every row under the
      # default scope), so reading it costs no query; otherwise loaded as usual.
      def organization
        current = Current.organization
        (current && current.subdomain == organization_subdomain) ? current : super
      end

      def assign_organization
        self.organization_subdomain ||= Current.organization&.subdomain
      end

      # Raises when this row belongs to an organization other than Current.organization (or there
      # is none), or when organization_subdomain was not selected (it cannot be checked, so it
      # fails closed). Skipped inside allow_cross_organization_queries.
      #
      #   Current.set(organization: acme) { Item.unscoped.find(17) }
      #   # OrganizationScopeError: Application::Models::Item: row 17 belongs to organization "globex",
      #   #   but the current organization is "acme"; ...
      #   Current.set(organization: acme) { Item.select(:name).first }
      #   # OrganizationScopeError: Application::Models::Item: organization_subdomain was not selected; ...
      def verify_organization!
        return if OrganizationRecord.cross_organization_queries?

        unless has_attribute?(:organization_subdomain)
          raise(
            OrganizationScopeError,
            "#{self.class.name}: organization_subdomain was not selected, so the row's organization cannot be " \
            "checked; add it to the select (select(:name, :organization_subdomain))"
          )
        end

        current = Current.organization&.subdomain
        return if current && organization_subdomain == current

        raise(
          OrganizationScopeError,
          "#{self.class.name}: row #{id.inspect} belongs to organization #{organization_subdomain.inspect}, but the " \
          "current organization is #{current.inspect}; wrap cross-organization code in " \
          "OrganizationRecord.allow_cross_organization_queries { }"
        )
      end

      # Runs the block with cross-organization queries allowed, on this thread only: no default
      # scope, no row checks. There is deliberately no global switch.
      #
      #   OrganizationRecord.allow_cross_organization_queries { Item.group(:organization_subdomain).count }
      #
      # Returns: the block's value
      def self.allow_cross_organization_queries(&block)
        Current.set(cross_organization_queries: true, &block)
      end

      # True inside allow_cross_organization_queries (on this thread).
      def self.cross_organization_queries?
        Current.cross_organization_queries == true
      end

      # The default scope's conditions.
      #
      #   organization_conditions(Item)  # inside Current.set(organization: acme) => {organization_subdomain: "acme"}
      #   organization_conditions(Item)  # inside allow_cross_organization_queries => {}
      #   organization_conditions(Item)  # with no organization => OrganizationScopeError
      #
      # model: the model being queried (named in the error)
      # Returns: Hash of where conditions
      def self.organization_conditions(model)
        return {} if cross_organization_queries?

        organization = Current.organization
        unless organization
          raise(
            OrganizationScopeError,
            "#{model.name}: no current organization; wrap the call in " \
            "Current.set(organization: ...) { } or OrganizationRecord.allow_cross_organization_queries { }"
          )
        end

        {organization_subdomain: organization.subdomain}
      end
    end
  end
end

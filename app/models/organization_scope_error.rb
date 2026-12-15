# frozen_string_literal: true

module Application
  module Models
    # Raised by OrganizationRecord when a query runs without a current organization, or loads or
    # saves another organization's row.
    class OrganizationScopeError < StandardError
    end
  end
end

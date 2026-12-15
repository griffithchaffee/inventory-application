# frozen_string_literal: true

module Application
  module Models
    # Per-request state, isolated per thread (ActiveSupport's isolation level is :thread), so
    # concurrent Puma requests never see each other's values. A Thread.new inside a request starts
    # without them (queries there fail closed). Always set it with a block, which restores the
    # previous values afterwards:
    #
    #   Current.set(organization: acme) { Item.count }
    #
    # There is no Rails executor: the router resets it after each request (TestCase after each
    # test). Never assign directly.
    #
    # organization: the Organization whose rows OrganizationRecord models read and write
    # cross_organization_queries: true inside OrganizationRecord.allow_cross_organization_queries
    class Current < ActiveSupport::CurrentAttributes
      attribute(:organization)
      attribute(:cross_organization_queries)
    end
  end
end

# frozen_string_literal: true

module Application
  module Models
    # A customer organization, served from <subdomain>.<APP_DOMAIN>. The subdomain is the primary
    # key; organization-owned tables reference it as organization_subdomain (OrganizationRecord),
    # and their foreign keys cascade a rename. Not organization-scoped itself.
    class Organization < ActiveRecord::Base
      # A DNS label: lowercase letters, digits and inner dashes, at most 63 characters (also a
      # check constraint on the table).
      SUBDOMAIN = /\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/

      normalizes(:subdomain, with: -> (subdomain) { subdomain.strip.downcase })

      validates(:subdomain, format: {with: SUBDOMAIN, message: "must be lowercase letters, digits and inner dashes"})
      validates(:name, presence: true)
    end
  end
end

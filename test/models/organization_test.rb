# frozen_string_literal: true

module Application
  module Models
    class OrganizationTest < TestCase
      def test_subdomain_is_the_primary_key_and_normalized
        organization = Organization.create!(subdomain: " Acme-Co ", name: "Acme")

        assert_equal("subdomain", Organization.primary_key)
        assert_equal("acme-co", organization.subdomain)
        assert_equal(organization, Organization.find("acme-co"))
      end

      def test_subdomain_must_be_a_dns_label
        %w[-acme acme- a_b a.b].each do |subdomain|
          refute_predicate(Organization.new(subdomain: subdomain, name: "X"), :valid?, subdomain)
        end
        assert_predicate(Organization.new(subdomain: "a1-b2", name: "X"), :valid?)
      end

      def test_name_is_required
        organization = Organization.new(subdomain: "acme")

        refute_predicate(organization, :valid?)
        assert_includes(organization.errors[:name], "can't be blank")
      end

      def test_database_rejects_an_invalid_subdomain
        assert_raises(ActiveRecord::StatementInvalid) do
          Organization.new(subdomain: "a_b", name: "X").save!(validate: false)
        end
      end
    end
  end
end

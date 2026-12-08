class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Liste contrôlée des applications derrière budgetlab (source de vérité unique).
  APPLICATIONS = %w[budgetlab anaco opera repere3].freeze
end

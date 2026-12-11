# frozen_string_literal: true

# Rôles disponibles par application (ex. anaco -> valideur / instructeur / lecteur).
class Role < ApplicationRecord
  has_many :habilitations, dependent: :restrict_with_error

  validates :application, presence: true, inclusion: { in: APPLICATIONS }
  validates :libelle, presence: true
  validates :code, presence: true, uniqueness: { scope: :application }

  # Colonnes et associations filtrables dans le back-office (Ransack / ActiveAdmin)
  def self.ransackable_attributes(_auth_object = nil)
    %w[id application code libelle created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[habilitations]
  end

  # Libellé lisible (back-office, listes déroulantes)
  def display_name
    "#{libelle} (#{application})"
  end
end

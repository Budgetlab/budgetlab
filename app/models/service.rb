# frozen_string_literal: true

# Référentiel contrôlé des services (ex. DCB Economie), rattachés à une application.
class Service < ApplicationRecord
  has_many :habilitations, dependent: :restrict_with_error

  validates :application, presence: true, inclusion: { in: APPLICATIONS }
  validates :libelle, presence: true, uniqueness: { scope: :application }

  # Colonnes et associations filtrables dans le back-office (Ransack / ActiveAdmin)
  def self.ransackable_attributes(_auth_object = nil)
    %w[id application libelle created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[habilitations]
  end

  # Libellé lisible (back-office, listes déroulantes)
  def display_name
    "#{libelle} (#{application})"
  end
end

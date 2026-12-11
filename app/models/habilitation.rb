# frozen_string_literal: true

# Droit d'accès d'un agent à une application, dans un service, avec un rôle.
# active = false => accès retiré (réversible), sort des listes par défaut.
class Habilitation < ApplicationRecord
  belongs_to :agent
  belongs_to :role
  belongs_to :service, optional: true
  belongs_to :granted_by, class_name: "Agent", foreign_key: :granted_by_agent_id,
                          optional: true, inverse_of: :granted_habilitations

  validates :application, presence: true, inclusion: { in: APPLICATIONS }
  validates :agent_id, uniqueness: { scope: :application }
  validate :role_matches_application

  scope :active, -> { where(active: true) }
  scope :gestionnaire, -> { where(gestionnaire: true) }

  # Colonnes et associations filtrables dans le back-office (Ransack / ActiveAdmin)
  def self.ransackable_attributes(_auth_object = nil)
    %w[id agent_id application role_id service_id gestionnaire granted_by_agent_id
       active created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[agent role service granted_by]
  end

  # Libellé lisible (back-office)
  def display_name
    "#{agent&.display_name} — #{application} (#{role_libelle})"
  end

  def role_libelle
    role&.libelle || "—"
  end

  def role_code
    role&.code
  end

  def service_libelle
    service&.libelle || "—"
  end

  private

  # Le rôle choisi doit appartenir à la même application que l'habilitation.
  def role_matches_application
    return if role.nil?
    return if role.application == application

    errors.add(:role, "n'appartient pas à l'application #{application}")
  end
end

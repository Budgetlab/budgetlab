# frozen_string_literal: true

# Rôles disponibles par application (ex. anaco -> valideur / instructeur / lecteur).
class Role < ApplicationRecord
  has_many :habilitations, dependent: :restrict_with_error

  validates :application, presence: true, inclusion: { in: APPLICATIONS }
  validates :libelle, presence: true
  validates :code, presence: true, uniqueness: { scope: :application }
end

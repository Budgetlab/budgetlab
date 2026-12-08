# frozen_string_literal: true

# Référentiel contrôlé des services (ex. DCB Economie), rattachés à une application.
class Service < ApplicationRecord
  has_many :habilitations, dependent: :restrict_with_error

  validates :application, presence: true, inclusion: { in: APPLICATIONS }
  validates :libelle, presence: true, uniqueness: { scope: :application }
end

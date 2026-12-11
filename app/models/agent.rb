# frozen_string_literal: true

# Un agent de l'État, identifié par ProConnect.
# status : pending (créé, jamais connecté) / active (connecté) / disabled (désactivé).
class Agent < ApplicationRecord
  STATUSES = %w[pending active disabled].freeze

  has_many :habilitations, dependent: :destroy
  has_many :services, through: :habilitations
  has_many :granted_habilitations, class_name: "Habilitation",
                                   foreign_key: :granted_by_agent_id,
                                   dependent: :nullify, inverse_of: :granted_by

  normalizes :email, with: ->(value) { value.to_s.strip.downcase.presence }

  validates :email, presence: true, uniqueness: { case_sensitive: false }
  validates :status, inclusion: { in: STATUSES }

  scope :active, -> { where(status: "active") }

  # Filtres de l'annuaire admin (onglet Agents).
  scope :in_organization, ->(org) { where(organization_label: org) }
  scope :never_connected, -> { where(last_sign_in_at: nil) }
  # Agents ayant au moins une habilitation active sur l'une des applications données (OU).
  scope :habilitated_on, ->(apps) {
    joins(:habilitations).where(habilitations: { active: true, application: apps }).distinct
  }

  # Recherche plein-texte sur le nom et le courriel (insensible à la casse).
  def self.matching(query)
    term = "%#{sanitize_sql_like(query.to_s.strip)}%"
    where("email ILIKE :t OR given_name ILIKE :t OR usual_name ILIKE :t", t: term)
  end

  # Colonnes et associations filtrables dans le back-office (Ransack / ActiveAdmin)
  def self.ransackable_attributes(_auth_object = nil)
    %w[id email status given_name usual_name organization_label proconnect_sub
       last_sign_in_at created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[habilitations services]
  end

  def display_name
    [given_name, usual_name].compact_blank.join(" ").presence || email
  end

  def initials
    source = [given_name, usual_name].compact_blank
    source = [email] if source.empty?
    source.map { |part| part[0] }.join.first(2).to_s.upcase
  end

  def admin?
    habilitations.active.joins(:role)
                 .where(application: "budgetlab", roles: { code: "administrateur" })
                 .exists?
  end

  # Crée ou met à jour l'agent à partir du retour ProConnect (OmniAuth).
  def self.from_omniauth(auth)
    claims = (auth.extra&.raw_info || {}).to_h.with_indifferent_access
    sub    = auth.uid.presence || claims[:sub]
    email  = (claims[:email] || auth.info&.email).to_s.strip.downcase

    agent = (find_by(proconnect_sub: sub) if sub.present?)
    agent ||= (find_by(email: email) if email.present?)
    agent ||= new

    agent.proconnect_sub     = sub if sub.present?
    agent.email              = email if email.present?
    agent.given_name         = claims[:given_name]
    agent.usual_name         = claims[:usual_name]
    agent.organization_label = claims[:organization_label]
    agent.last_sign_in_at    = Time.current
    agent.status             = "active"
    agent.save!
    agent.bootstrap_admin_if_first!
    agent
  end

  # Amorçage : le tout premier agent connecté devient administrateur budgetlab
  # (sinon personne ne pourrait attribuer la première habilitation).
  def bootstrap_admin_if_first!
    admin_role = Role.find_by(application: "budgetlab", code: "administrateur")
    return if admin_role.nil?
    return if Habilitation.joins(:role)
                          .where(application: "budgetlab", roles: { code: "administrateur" })
                          .exists?

    habilitations.create!(application: "budgetlab", role: admin_role, gestionnaire: true, active: true)
  end
end

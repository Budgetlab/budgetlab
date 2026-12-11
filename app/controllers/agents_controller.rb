# frozen_string_literal: true

# Agents : profil de l'agent connecté (/profil), fiche d'un agent (/agents/:id,
# réservée aux admins) et création d'un agent.
class AgentsController < ApplicationController
  before_action :require_login
  before_action :require_admin, only: %i[index new create destroy]

  PANEL = "tab-agents-panel"

  # Tableau des agents filtré, rendu dans le turbo_frame « agents-table ».
  def index
    @agents = filtered_agents
    render partial: "agents_table", locals: { agents: @agents }
  end

  # Formulaire d'ajout d'agent chargé dans la modale (turbo_frame :modal).
  def new
    @agent = Agent.new
    @hab_ref = {
      services: Service.order(:application, :libelle).group_by(&:application)
                       .transform_values { |list| list.map { |s| { id: s.id, libelle: s.libelle } } },
      roles: Role.order(:application, :code).group_by(&:application)
                 .transform_values { |list| list.map { |r| { id: r.id, libelle: r.libelle } } }
    }
  end

  def show
    @agent =
      if params[:id].present? && params[:id] != current_agent.id.to_s
        unless current_agent.admin?
          redirect_to(profil_path, alert: "Accès réservé aux administrateurs.") and return
        end
        Agent.find(params[:id])
      else
        current_agent
      end

    @own_profile = @agent == current_agent
    # Un admin peut gérer les habilitations de n'importe quel agent (son profil ou une fiche).
    @can_manage = current_agent.admin?

    # Bloc « Mes applications » : habilitations hors budgetlab (le portail lui-même).
    # Les accès retirés ne sont affichés que sur la fiche d'un AUTRE agent (tableau de gestion) ;
    # sur son propre profil (cartes) comme pour un agent non-admin, on ne montre que les actifs.
    habilitations = @agent.habilitations.where.not(application: "budgetlab")
                          .includes(:role, :service, :granted_by)
    show_inactive = @can_manage && !@own_profile
    habilitations = habilitations.active unless show_inactive
    @habilitations = habilitations.order(:application)

    # Console d'admin (annuaire, services, rôles) : uniquement sur son propre profil d'admin.
    @admin_console = @can_manage && @own_profile
    if @admin_console
      # Référentiels pour les onglets Services / Rôles.
      @services_by_app = Service.order(:application, :libelle).group_by(&:application)
      @roles_by_app = Role.order(:application, :code).group_by(&:application)
      @agents = filtered_agents
      @organizations = organization_options
      # Nombre d'habilitations actives par service / par rôle (clé = id).
      @active_hab_by_service = Habilitation.active.where.not(service_id: nil).group(:service_id).count
      @active_hab_by_role = Habilitation.active.group(:role_id).count
    end
  end

  # Crée (ou retrouve par courriel) un agent et, si une application est choisie,
  # lui attribue directement une habilitation.
  def create
    email = agent_params[:email].to_s.strip.downcase.presence
    agent = Agent.find_or_initialize_by(email: email)
    created = agent.new_record?
    agent.status = "pending" if created
    agent.given_name = agent_params[:given_name] if agent_params[:given_name].present?
    agent.usual_name = agent_params[:usual_name] if agent_params[:usual_name].present?

    ActiveRecord::Base.transaction do
      agent.save!
      if habilitation_params[:application].present?
        agent.habilitations.create!(
          application: habilitation_params[:application],
          role_id: habilitation_params[:role_id],
          service_id: habilitation_params[:service_id].presence,
          gestionnaire: habilitation_params[:gestionnaire],
          granted_by: current_agent,
          active: true
        )
      end
    end

    redirect_to profil_path(anchor: PANEL),
                notice: (created ? "Agent « #{agent.email} » créé." : "Agent « #{agent.email} » mis à jour.")
  rescue ActiveRecord::RecordInvalid => e
    redirect_to profil_path(anchor: PANEL), alert: e.record.errors.full_messages.to_sentence
  end

  # Supprime un agent, uniquement s'il ne possède aucune habilitation.
  def destroy
    agent = Agent.find(params[:id])

    if agent == current_agent
      redirect_to(profil_path(anchor: PANEL), alert: "Vous ne pouvez pas supprimer votre propre compte.") and return
    end
    if agent.habilitations.exists?
      redirect_to(agent_path(agent),
                  alert: "Impossible de supprimer un agent qui possède des habilitations.") and return
    end

    email = agent.email
    agent.destroy
    redirect_to profil_path(anchor: PANEL), notice: "Agent « #{email} » supprimé."
  end

  private

  # Applique les filtres de l'onglet Agents (recherche, organisme, apps, tri / jamais connecté).
  def filtered_agents
    scope = Agent.includes(:habilitations)
    scope = scope.matching(params[:q]) if params[:q].present?
    scope = scope.in_organization(params[:org]) if params[:org].present?

    apps = Array(params[:apps]).select(&:present?) & ApplicationRecord::APPLICATIONS
    scope = scope.habilitated_on(apps) if apps.any?

    case params[:sort]
    when "never"
      scope.never_connected.order(:usual_name, :email)
    when "old"
      scope.order(Arel.sql("last_sign_in_at ASC NULLS LAST"), :usual_name, :email)
    else
      scope.order(Arel.sql("last_sign_in_at DESC NULLS LAST"), :usual_name, :email)
    end
  end

  # Organismes distincts pour le menu déroulant.
  def organization_options
    Agent.where.not(organization_label: [nil, ""])
         .distinct.order(:organization_label).pluck(:organization_label)
  end

  def agent_params
    params.require(:agent).permit(:email, :given_name, :usual_name)
  end

  def habilitation_params
    params.fetch(:habilitation, {}).permit(:application, :role_id, :service_id, :gestionnaire)
  end
end

# frozen_string_literal: true

# Agents : profil de l'agent connecté (/profil), fiche d'un agent (/agents/:id,
# réservée aux admins) et création d'un agent.
class AgentsController < ApplicationController
  before_action :require_login
  before_action :require_admin, only: :create

  PANEL = "tab-agents-panel"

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
    # Un admin voit aussi les accès retirés (affichés grisés) ; un agent ne voit que les actifs.
    habilitations = @agent.habilitations.where.not(application: "budgetlab")
    habilitations = habilitations.active unless @can_manage
    @habilitations = habilitations.order(:application)

    if @can_manage
      # Référentiels nécessaires à la modale « Ajouter une habilitation ».
      @services_by_app = Service.order(:application, :libelle).group_by(&:application)
      @roles_by_app = Role.order(:application, :code).group_by(&:application)
    end

    # Console d'admin (annuaire, services, rôles) : uniquement sur son propre profil d'admin.
    @admin_console = @can_manage && @own_profile
    if @admin_console
      @agents = Agent.includes(:habilitations).order(:usual_name, :email)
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

  private

  def agent_params
    params.require(:agent).permit(:email, :given_name, :usual_name)
  end

  def habilitation_params
    params.fetch(:habilitation, {}).permit(:application, :role_id, :service_id, :gestionnaire)
  end
end

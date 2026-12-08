# frozen_string_literal: true

# Gestion des habilitations d'un agent (réservée aux administrateurs budgetlab).
class HabilitationsController < ApplicationController
  before_action :require_login
  before_action :require_admin

  def create
    agent = Agent.find(params[:agent_id])
    agent.habilitations.create!(
      application: habilitation_params[:application],
      role_id: habilitation_params[:role_id],
      service_id: habilitation_params[:service_id].presence,
      gestionnaire: habilitation_params[:gestionnaire],
      granted_by: current_agent,
      active: true
    )
    redirect_to target(agent), notice: "Habilitation ajoutée pour « #{agent.email} »."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to target(agent), alert: e.record.errors.full_messages.to_sentence
  end

  # Modifie une habilitation (rôle / service / gestionnaire) ou son activation
  # (retrait = active:false, réactivation = active:true). L'application n'est pas modifiable.
  def update
    agent = Agent.find(params[:agent_id])
    habilitation = agent.habilitations.find(params[:id])
    habilitation.update!(update_params)
    redirect_to target(agent), notice: update_notice(habilitation)
  rescue ActiveRecord::RecordInvalid => e
    redirect_to target(agent), alert: e.record.errors.full_messages.to_sentence
  end

  private

  def update_notice(habilitation)
    if update_params.key?("active")
      habilitation.active? ? "Accès à #{habilitation.application} réactivé." : "Accès à #{habilitation.application} retiré."
    else
      "Habilitation #{habilitation.application} modifiée."
    end
  end

  # Retour vers son propre profil ou vers la fiche de l'agent concerné.
  def target(agent)
    agent == current_agent ? profil_path : agent_path(agent)
  end

  def habilitation_params
    params.require(:habilitation).permit(:application, :role_id, :service_id, :gestionnaire)
  end

  # L'application n'est jamais modifiable après création.
  def update_params
    permitted = params.require(:habilitation).permit(:role_id, :service_id, :gestionnaire, :active)
    permitted[:service_id] = permitted[:service_id].presence if permitted.key?(:service_id)
    permitted
  end
end

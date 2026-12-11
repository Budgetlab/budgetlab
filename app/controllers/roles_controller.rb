# frozen_string_literal: true

# Gestion du référentiel des rôles (onglet « Rôles » du profil admin).
class RolesController < ApplicationController
  before_action :require_login
  before_action :require_admin

  PANEL = "tab-roles-panel"

  # Formulaire d'ajout chargé dans la modale (turbo_frame :modal). L'application est fixée.
  def new
    @role = Role.new(application: params[:application])
  end

  # Formulaire d'édition chargé dans la modale (turbo_frame :modal).
  def edit
    @role = Role.find(params[:id])
  end

  def create
    role = Role.new(create_params)
    if role.save
      redirect_to_roles "Rôle « #{role.libelle} » créé."
    else
      redirect_to_roles nil, role.errors.full_messages.to_sentence
    end
  end

  def update
    role = Role.find(params[:id])
    if role.update(update_params)
      redirect_to_roles "Rôle renommé en « #{role.libelle} »."
    else
      redirect_to_roles nil, role.errors.full_messages.to_sentence
    end
  end

  def destroy
    role = Role.find(params[:id])
    if role.destroy
      redirect_to_roles "Rôle « #{role.libelle} » supprimé."
    else
      redirect_to_roles nil, "Suppression impossible : des habilitations utilisent ce rôle."
    end
  end

  private

  def redirect_to_roles(notice = nil, alert = nil)
    redirect_to profil_path(anchor: PANEL), notice: notice, alert: alert
  end

  # Le code est l'identifiant stable du rôle : fixé à la création, non modifiable ensuite.
  def create_params
    params.require(:role).permit(:application, :code, :libelle)
  end

  def update_params
    params.require(:role).permit(:libelle)
  end
end

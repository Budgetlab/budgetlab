# frozen_string_literal: true

# Gestion du référentiel des services (onglet « Services » du profil admin).
class ServicesController < ApplicationController
  before_action :require_login
  before_action :require_admin

  PANEL = "tab-services-panel"

  # Formulaire d'ajout chargé dans la modale (turbo_frame :modal). L'application est fixée.
  def new
    @service = Service.new(application: params[:application])
  end

  # Formulaire d'édition chargé dans la modale (turbo_frame :modal).
  def edit
    @service = Service.find(params[:id])
  end

  def create
    service = Service.new(create_params)
    if service.save
      redirect_to_services "Service « #{service.libelle} » créé."
    else
      redirect_to_services nil, service.errors.full_messages.to_sentence
    end
  end

  def update
    service = Service.find(params[:id])
    if service.update(update_params)
      redirect_to_services "Service renommé en « #{service.libelle} »."
    else
      redirect_to_services nil, service.errors.full_messages.to_sentence
    end
  end

  def destroy
    service = Service.find(params[:id])
    if service.destroy
      redirect_to_services "Service « #{service.libelle} » supprimé."
    else
      redirect_to_services nil, "Suppression impossible : des habilitations utilisent ce service."
    end
  end

  private

  def redirect_to_services(notice = nil, alert = nil)
    redirect_to profil_path(anchor: PANEL), notice: notice, alert: alert
  end

  # L'application est fixée à la création et n'est plus modifiable ensuite.
  def create_params
    params.require(:service).permit(:application, :libelle)
  end

  def update_params
    params.require(:service).permit(:libelle)
  end
end

# frozen_string_literal: true

module Api
  # Base des endpoints internes consommés par les applications satellites.
  # Authentification = cookie de session budgetlab relayé par l'appli (Rails le
  # déchiffre, `current_agent` est résolu comme pour une page). La protection
  # CSRF par jeton est désactivée (appels serveur-à-serveur sans jeton) ; la
  # CSRF navigateur est couverte par le cookie en `SameSite=Lax`.
  class BaseController < ApplicationController
    skip_before_action :verify_authenticity_token
    before_action :require_agent!

    private

    def require_agent!
      head :unauthorized if current_agent.nil?
    end

    # Valide et renvoie le paramètre `app`, ou rend 400 et renvoie nil.
    def require_application
      app = params[:app].to_s
      return app if ApplicationRecord::APPLICATIONS.include?(app)

      render json: { error: "application inconnue" }, status: :bad_request
      nil
    end

    # Périmètre de gestion de l'appelant sur une application :
    #   { admin: true,  service_id: nil }  → admin budgetlab (toutes les habilitations)
    #   { admin: false, service_id: N }    → gestionnaire de CE service
    #   nil                                → ni admin ni gestionnaire → interdit
    def management_for(application)
      return { admin: true, service_id: nil } if current_agent.admin?

      hab = current_agent.habilitations.active
                         .find_by(application: application, gestionnaire: true)
      hab ? { admin: false, service_id: hab.service_id } : nil
    end
  end
end

# frozen_string_literal: true

class SessionsController < ApplicationController
  # Le callback OIDC est une redirection du fournisseur (GET) : l'état CSRF
  # est déjà validé par OmniAuth lors de la phase de requête.
  skip_before_action :verify_authenticity_token, only: :create

  def new
    redirect_to profil_path if agent_signed_in?
  end

  def create
    auth  = request.env["omniauth.auth"]
    agent = Agent.from_omniauth(auth)

    reset_session
    session[:agent_id] = agent.id
    session[:id_token] = auth.dig("credentials", "id_token")

    redirect_to profil_path, notice: "Connexion réussie via ProConnect."
  rescue StandardError => e
    Rails.logger.error("[ProConnect] echec de creation de session : #{e.class} - #{e.message}")
    redirect_to login_path, alert: "La connexion a échoué. Merci de réessayer."
  end

  def failure
    Rails.logger.warn("[ProConnect] echec d'authentification : #{params[:message] || 'inconnue'}")
    redirect_to login_path, alert: "Connexion ProConnect refusée ou annulée."
  end

  # Déconnexion initiée par le service (RP-initiated logout) vers ProConnect.
  def destroy
    id_token = session[:id_token]
    reset_session

    if id_token.present?
      query = {
        id_token_hint: id_token,
        post_logout_redirect_uri: ENV["PROCONNECT_POST_LOGOUT_REDIRECT_URI"],
        state: SecureRandom.hex(32)
      }.to_query
      redirect_to "#{ENV['PROCONNECT_ISSUER']}/session/end?#{query}", allow_other_host: true
    else
      redirect_to root_path, notice: "Vous êtes déconnecté·e."
    end
  end

  # Callback de fin de session ProConnect (post_logout_redirect_uri).
  def logout_callback
    reset_session
    redirect_to root_path, notice: "Vous êtes déconnecté·e de ProConnect."
  end
end

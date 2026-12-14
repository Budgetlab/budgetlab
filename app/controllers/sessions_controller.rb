# frozen_string_literal: true

class SessionsController < ApplicationController
  # Le callback OIDC est une redirection du fournisseur (GET) : l'état CSRF
  # est déjà validé par OmniAuth lors de la phase de requête.
  skip_before_action :verify_authenticity_token, only: :create

  ACCESS_DENIED_MESSAGE =
    "Vous n'avez pas accès aux applications de BudgetLab. Veuillez contacter un gestionnaire si besoin."

  def new
    redirect_to profil_path if agent_signed_in?
  end

  def create
    auth  = request.env["omniauth.auth"]
    agent = Agent.find_and_update_from_omniauth(auth)

    # Agent inconnu (ou désactivé) : on le déconnecte de ProConnect pour repartir
    # comme à la première visite — sinon sa session ProConnect encore active le
    # ré-authentifierait en silence avec le même compte, sans redemander l'adresse.
    if agent.nil?
      id_token = auth.dig("credentials", "id_token")
      reset_session
      logout_url = proconnect_logout_url(id_token)
      if logout_url
        session[:access_denied] = true
        redirect_to logout_url, allow_other_host: true
      else
        redirect_to login_path, alert: ACCESS_DENIED_MESSAGE
      end
      return
    end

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
    logout_url = proconnect_logout_url(session[:id_token])
    reset_session

    if logout_url
      redirect_to logout_url, allow_other_host: true
    else
      redirect_to root_path, notice: "Vous êtes déconnecté·e."
    end
  end

  # Callback de fin de session ProConnect (post_logout_redirect_uri).
  # Si la déconnexion faisait suite à un accès refusé, on renvoie vers la page de
  # connexion avec le message dédié ; sinon c'est une déconnexion volontaire.
  def logout_callback
    denied = session[:access_denied]
    reset_session

    if denied
      redirect_to login_path, alert: ACCESS_DENIED_MESSAGE
    else
      redirect_to root_path, notice: "Vous êtes déconnecté·e de ProConnect."
    end
  end

  private

  # Construit l'URL de fin de session ProConnect (RP-initiated logout), ou nil si
  # on n'a pas d'id_token (impossible de déconnecter proprement le fournisseur).
  def proconnect_logout_url(id_token)
    return nil if id_token.blank? || ENV["PROCONNECT_ISSUER"].blank?

    query = {
      id_token_hint: id_token,
      post_logout_redirect_uri: ENV["PROCONNECT_POST_LOGOUT_REDIRECT_URI"],
      state: SecureRandom.hex(32)
    }.to_query
    "#{ENV['PROCONNECT_ISSUER']}/session/end?#{query}"
  end
end

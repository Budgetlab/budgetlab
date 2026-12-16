# frozen_string_literal: true

# Configuration ProConnect, résolue avec priorité aux variables d'environnement
# puis repli sur les credentials chiffrés :
#   - dev   : .env.local fournit toutes les variables (clés d'INTÉGRATION) ;
#   - prod  : .env fournit les valeurs non sensibles (issuer, client_id,
#             redirect_uri, post_logout_redirect_uri) et le client_secret, absent
#             de l'environnement, retombe sur config/credentials.yml.enc.
module Proconnect
  module_function

  def issuer
    fetch("PROCONNECT_ISSUER", :issuer)
  end

  def client_id
    fetch("PROCONNECT_CLIENT_ID", :client_id)
  end

  def client_secret
    fetch("PROCONNECT_CLIENT_SECRET", :client_secret)
  end

  def redirect_uri
    fetch("PROCONNECT_REDIRECT_URI", :redirect_uri)
  end

  def post_logout_redirect_uri
    fetch("PROCONNECT_POST_LOGOUT_REDIRECT_URI", :post_logout_redirect_uri)
  end

  # Variable d'environnement si présente (non vide), sinon credentials chiffrés.
  def fetch(env_key, credential_key)
    ENV[env_key].presence || Rails.application.credentials.dig(:proconnect, credential_key)
  end
end

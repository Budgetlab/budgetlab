# frozen_string_literal: true

# Authentification ProConnect (OpenID Connect) — budgetlab, fournisseur de service.
# Les endpoints sont récupérés par discovery depuis l'issuer.
# Les secrets proviennent de variables d'environnement (voir .env, non commité).

require Rails.root.join("lib/omniauth/strategies/proconnect")

proconnect_host =
  begin
    URI(ENV.fetch("PROCONNECT_ISSUER", "https://fca.integ01.dev-agentconnect.fr/api/v2")).host
  rescue URI::InvalidURIError
    "fca.integ01.dev-agentconnect.fr"
  end

Rails.application.config.middleware.use OmniAuth::Builder do
  # Stratégie dédiée (décode le userinfo JWT signé de ProConnect) — voir
  # lib/omniauth/strategies/proconnect.rb
  provider :proconnect,
           issuer: ENV["PROCONNECT_ISSUER"],
           discovery: true,
           scope: %i[openid given_name usual_name email siret uid idp_id organization_label],
           response_type: :code,
           uid_field: "sub",
           client_auth_method: :post, # ProConnect attend client_secret_post
           pkce: false,
           # Le gem intercepte tout chemin commençant par "<request_path>/logout"
           # (ici /auth/proconnect/logout...) et redirige vers end_session avant le
           # routing Rails — ce qui détournait notre callback de déconnexion
           # /auth/proconnect/logout/callback. On gère le RP-logout nous-mêmes dans
           # Sessions#destroy, donc on neutralise ce handler avec un chemin inutilisé.
           logout_path: "/_rp_logout_unused",
           client_options: {
             identifier: ENV["PROCONNECT_CLIENT_ID"],
             secret: ENV["PROCONNECT_CLIENT_SECRET"],
             redirect_uri: ENV["PROCONNECT_REDIRECT_URI"],
             scheme: "https",
             host: proconnect_host,
             port: 443
           }
end

# OmniAuth 2 : la phase de requête doit être un POST protégé par CSRF.
OmniAuth.config.allowed_request_methods = %i[post]
OmniAuth.config.silence_get_warning = true

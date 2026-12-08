# frozen_string_literal: true

require "omniauth_openid_connect"

module OmniAuth
  module Strategies
    # Stratégie ProConnect.
    #
    # ProConnect renvoie le /userinfo sous forme de JWT signé (application/jwt)
    # dès qu'un algorithme de signature est configuré pour l'application.
    # openid_connect 2.5.0 ne sait décoder que du JSON (il fait
    # `res.body.with_indifferent_access`), ce qui lève une NoMethodError sur la
    # chaîne JWT. On redéfinit donc user_info pour décoder et vérifier la
    # signature du JWT userinfo avec les mêmes clés que l'id_token (JWKS du
    # discovery pour RS256/ES256, secret client pour HS256).
    class Proconnect < OmniAuth::Strategies::OpenIDConnect
      option :name, "proconnect"

      def user_info
        return @user_info if @user_info

        claims = fetch_userinfo_claims
        claims = claims.merge(decode_id_token(access_token.id_token).raw_attributes) if access_token.id_token

        @user_info = ::OpenIDConnect::ResponseObject::UserInfo.new(claims)
      end

      private

      # Récupère les claims du /userinfo, qu'il soit renvoyé en JSON ou en JWT signé.
      def fetch_userinfo_claims
        body = access_token.get(client.userinfo_uri).body

        case body
        when Hash
          body
        when String
          # JWT signé : décodage + vérification de signature (réutilise la
          # logique de décodage d'id_token : JWKS pour RS/ES, secret pour HS).
          decode_id_token(body).raw_attributes
        else
          body.respond_to?(:to_hash) ? body.to_hash : {}
        end
      end
    end
  end
end

# frozen_string_literal: true

module Api
  # Endpoint d'introspection pour les applications satellites (anaco, opera,
  # repere3). L'appli appelante relaie le cookie de session budgetlab : Rails le
  # déchiffre ici (budgetlab seul détient la clé) et `current_agent` est résolu
  # comme pour une page normale. On renvoie l'identité + l'habilitation de l'agent
  # pour l'application passée en paramètre (`?app=anaco`).
  #
  # Réponses :
  #   200 — agent connecté et habilité sur l'application
  #   400 — paramètre `app` manquant ou inconnu
  #   401 — pas de session budgetlab valide (l'appli redirige vers le login)
  #   403 — agent désactivé, ou sans habilitation active sur cette application
  class AgentsController < BaseController
    def me
      app = require_application or return

      agent = current_agent # non nil : garanti par le before_action require_agent!
      return head :forbidden if agent.status == "disabled"

      habilitation = agent.habilitations.active.find_by(application: app)
      return head :forbidden if habilitation.nil?

      # Données strictement nécessaires à l'affichage (profil) et au rattachement
      # au compte de service côté satellite. Pas de cache côté client : données
      # propres à l'agent et à sa session.
      response.headers["Cache-Control"] = "no-store"
      render json: {
        sub: agent.proconnect_sub,
        email: agent.email,
        display_name: agent.display_name,
        organization_label: agent.organization_label,
        application: app,
        role: habilitation.role.code,
        role_libelle: habilitation.role.libelle,
        service: habilitation.service&.libelle,
        gestionnaire: habilitation.gestionnaire
      }
    end
  end
end

# frozen_string_literal: true

module Api
  # Gestion déléguée des habilitations, consommée par l'écran « Gérer les
  # utilisateurs » de chaque appli. L'appelant (résolu via le cookie budgetlab
  # relayé) doit être `gestionnaire = true` sur l'application visée — il n'agit
  # alors que sur SON service — ou administrateur budgetlab (sans filtre de
  # service). Sinon 403.
  class HabilitationsController < BaseController
    # GET /api/habilitations?app=anaco
    def index
      app  = require_application or return
      mgmt = management_for(app) or return head(:forbidden)

      scope = Habilitation.active.where(application: app)
      scope = scope.where(service_id: mgmt[:service_id]) unless mgmt[:admin]
      scope = scope.includes(:agent, :role, :service).order(:created_at)

      render json: scope.map { |habilitation| serialize(habilitation) }
    end

    # POST /api/habilitations  { app, email, role, service_id?, gestionnaire? }
    def create
      app  = require_application or return
      mgmt = management_for(app) or return head(:forbidden)

      email = params[:email].to_s.strip.downcase
      return error("email requis") if email.blank?

      role = Role.find_by(application: app, code: params[:role])
      return error("rôle inconnu pour #{app}") if role.nil?

      service_id = resolve_service_id(app, mgmt)
      return error("service invalide pour #{app}") if service_id == :invalid

      # Nommer un gestionnaire est réservé à l'administrateur budgetlab.
      grant_gestionnaire = mgmt[:admin] && boolean(params[:gestionnaire])

      habilitation = nil
      ActiveRecord::Base.transaction do
        agent = Agent.find_by(email: email) || Agent.create!(email: email, status: "pending")

        if agent.habilitations.exists?(application: app)
          return render json: { error: "l'agent a déjà une habilitation sur #{app}" },
                        status: :conflict
        end

        habilitation = agent.habilitations.create!(
          application: app, role: role, service_id: service_id,
          gestionnaire: grant_gestionnaire, active: true, granted_by: current_agent
        )
      end

      render json: serialize(habilitation), status: :created
    rescue ActiveRecord::RecordInvalid => e
      error(e.record.errors.full_messages.join(", "))
    end

    # PATCH /api/habilitations/:id  { role?, gestionnaire? }
    def update
      habilitation = find_manageable or return

      if params.key?(:role)
        role = Role.find_by(application: habilitation.application, code: params[:role])
        return error("rôle inconnu") if role.nil?

        habilitation.role = role
      end
      if current_agent.admin? && params.key?(:gestionnaire)
        habilitation.gestionnaire = boolean(params[:gestionnaire])
      end

      habilitation.save!
      render json: serialize(habilitation)
    rescue ActiveRecord::RecordInvalid => e
      error(e.record.errors.full_messages.join(", "))
    end

    # DELETE /api/habilitations/:id — retrait réversible (active = false).
    def destroy
      habilitation = find_manageable or return

      if habilitation.agent_id == current_agent.id
        return error("vous ne pouvez pas retirer votre propre accès")
      end

      habilitation.update!(active: false)
      head :no_content
    end

    private

    # Charge l'habilitation ciblée et vérifie que l'appelant peut la gérer
    # (admin, ou gestionnaire du même service). Rend 404/403 et renvoie nil sinon.
    def find_manageable
      habilitation = Habilitation.find_by(id: params[:id])
      if habilitation.nil?
        head :not_found
        return nil
      end

      mgmt = management_for(habilitation.application)
      unless mgmt && (mgmt[:admin] || habilitation.service_id == mgmt[:service_id])
        head :forbidden
        return nil
      end

      habilitation
    end

    # Service cible : imposé au service du gestionnaire ; l'admin peut le choisir
    # (doit appartenir à l'application) ou le laisser vide. `:invalid` si le
    # service passé par l'admin n'appartient pas à l'application.
    def resolve_service_id(app, mgmt)
      return mgmt[:service_id] unless mgmt[:admin]
      return nil if params[:service_id].blank?

      if Service.exists?(id: params[:service_id], application: app)
        params[:service_id].to_i
      else
        :invalid
      end
    end

    def serialize(habilitation)
      {
        id: habilitation.id,
        application: habilitation.application,
        agent: {
          id: habilitation.agent_id,
          display_name: habilitation.agent.display_name,
          email: habilitation.agent.email,
          status: habilitation.agent.status
        },
        role: habilitation.role.code,
        role_libelle: habilitation.role.libelle,
        service: habilitation.service&.libelle,
        gestionnaire: habilitation.gestionnaire,
        active: habilitation.active
      }
    end

    def boolean(value)
      ActiveModel::Type::Boolean.new.cast(value)
    end

    def error(message, status: :unprocessable_entity)
      render json: { error: message }, status: status
    end
  end
end

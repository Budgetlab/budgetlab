# frozen_string_literal: true

# Libellé traduit d'un statut d'agent (config/locales/active_admin.fr.yml)
agent_status_label = ->(status) { I18n.t("activerecord.values.agent.status.#{status}", default: status.to_s.humanize) }
agent_status_options = -> { Agent::STATUSES.map { |s| [agent_status_label.call(s), s] } }

ActiveAdmin.register Agent do
  menu priority: 1

  # proconnect_sub et last_sign_in_at sont renseignés par ProConnect : non modifiables ici.
  permit_params :email, :status, :given_name, :usual_name, :organization_label

  includes :habilitations

  scope :all, default: true
  Agent::STATUSES.each do |status|
    scope(status.to_sym) { |agents| agents.where(status: status) }
  end

  filter :email
  filter :given_name
  filter :usual_name
  filter :organization_label
  filter :status, as: :select, collection: agent_status_options
  filter :last_sign_in_at
  filter :created_at

  index do
    selectable_column
    id_column
    column :email
    column :given_name
    column :usual_name
    column :organization_label
    column(:status) { |agent| status_tag agent_status_label.call(agent.status), class: agent.status }
    column :last_sign_in_at
    column(Habilitation.model_name.human(count: 2)) { |agent| agent.habilitations.size }
    actions
  end

  show do
    attributes_table do
      row :id
      row :email
      row :given_name
      row :usual_name
      row :organization_label
      row(:status) { |agent| status_tag agent_status_label.call(agent.status), class: agent.status }
      row :proconnect_sub
      row :last_sign_in_at
      row :created_at
      row :updated_at
    end

    panel Habilitation.model_name.human(count: 2) do
      table_for agent.habilitations.includes(:role, :service, :granted_by) do
        column(:application)
        column(:role) { |h| h.role && link_to(h.role_libelle, admin_role_path(h.role)) }
        column(:service) { |h| h.service && link_to(h.service_libelle, admin_service_path(h.service)) }
        column(:gestionnaire)
        column(:active)
        column(:granted_by) { |h| h.granted_by && link_to(h.granted_by.display_name, admin_agent_path(h.granted_by)) }
        column("") { |h| link_to I18n.t("active_admin.view"), admin_habilitation_path(h) }
      end
    end
  end

  form do |f|
    f.semantic_errors
    f.inputs do
      f.input :email
      f.input :given_name
      f.input :usual_name
      f.input :organization_label
      f.input :status, as: :select, include_blank: false,
                       collection: agent_status_options.call
    end
    f.actions
  end
end

# frozen_string_literal: true

ActiveAdmin.register Habilitation do
  menu priority: 2

  permit_params :agent_id, :application, :role_id, :service_id, :gestionnaire, :granted_by_agent_id, :active

  includes :agent, :role, :service, :granted_by

  # Une habilitation créée depuis le back-office est attribuée par l'admin connecté.
  before_create do |habilitation|
    habilitation.granted_by ||= current_agent
  end

  scope :all, default: true
  scope :active
  scope(:inactive) { |habilitations| habilitations.where(active: false) }

  filter :agent, collection: -> { Agent.order(:email) }
  filter :application, as: :select, collection: -> { ApplicationRecord::APPLICATIONS }
  filter :role, collection: -> { Role.order(:application, :libelle) }
  filter :service, collection: -> { Service.order(:application, :libelle) }
  filter :gestionnaire
  filter :active
  filter :granted_by, collection: -> { Agent.order(:email) }
  filter :created_at

  index do
    selectable_column
    id_column
    column(:agent) { |h| link_to h.agent.display_name, admin_agent_path(h.agent) }
    column :application
    column(:role) { |h| h.role && link_to(h.role_libelle, admin_role_path(h.role)) }
    column(:service) { |h| h.service && link_to(h.service_libelle, admin_service_path(h.service)) }
    column :gestionnaire
    column :active
    column(:granted_by) { |h| h.granted_by && link_to(h.granted_by.display_name, admin_agent_path(h.granted_by)) }
    column :created_at
    actions
  end

  show do
    attributes_table do
      row :id
      row :agent
      row :application
      row :role
      row :service
      row :gestionnaire
      row :active
      row :granted_by
      row :created_at
      row :updated_at
    end
  end

  form do |f|
    f.semantic_errors(*f.object.errors.attribute_names)
    f.inputs do
      f.input :agent, collection: Agent.order(:email)
      f.input :application, as: :select, collection: ApplicationRecord::APPLICATIONS, include_blank: false
      f.input :role, collection: Role.order(:application, :libelle),
                     hint: I18n.t("active_admin.hints.habilitation.role")
      f.input :service, collection: Service.order(:application, :libelle)
      f.input :gestionnaire
      f.input :active
      f.input :granted_by, collection: Agent.order(:email)
    end
    f.actions
  end
end

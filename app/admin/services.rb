# frozen_string_literal: true

ActiveAdmin.register Service do
  menu priority: 4

  permit_params :application, :libelle

  # Suppression impossible tant que des habilitations y sont rattachées
  # (dependent: :restrict_with_error) : on l'explique au lieu d'échouer en silence.
  config.batch_actions = false

  controller do
    def destroy
      destroy! do |_success, failure|
        failure.html { redirect_to resource_path(resource), alert: resource.errors.full_messages.to_sentence }
      end
    end
  end

  filter :application, as: :select, collection: -> { ApplicationRecord::APPLICATIONS }
  filter :libelle
  filter :created_at

  index do
    id_column
    column :application
    column :libelle
    column(Habilitation.model_name.human(count: 2)) { |service| service.habilitations.count }
    column :created_at
    actions
  end

  show do
    attributes_table do
      row :id
      row :application
      row :libelle
      row :created_at
      row :updated_at
    end

    panel Habilitation.model_name.human(count: 2) do
      table_for service.habilitations.includes(:agent, :role) do
        column(:agent) { |h| link_to h.agent.display_name, admin_agent_path(h.agent) }
        column(:role) { |h| h.role_libelle }
        column(:active)
        column("") { |h| link_to I18n.t("active_admin.view"), admin_habilitation_path(h) }
      end
    end
  end

  form do |f|
    f.semantic_errors
    f.inputs do
      f.input :application, as: :select, collection: ApplicationRecord::APPLICATIONS, include_blank: false
      f.input :libelle
    end
    f.actions
  end
end

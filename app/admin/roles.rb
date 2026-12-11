# frozen_string_literal: true

ActiveAdmin.register Role do
  menu priority: 3

  permit_params :application, :code, :libelle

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
  filter :code
  filter :libelle
  filter :created_at

  index do
    id_column
    column :application
    column :code
    column :libelle
    column(Habilitation.model_name.human(count: 2)) { |role| role.habilitations.count }
    column :created_at
    actions
  end

  show do
    attributes_table do
      row :id
      row :application
      row :code
      row :libelle
      row :created_at
      row :updated_at
    end

    panel Habilitation.model_name.human(count: 2) do
      table_for role.habilitations.includes(:agent, :service) do
        column(:agent) { |h| link_to h.agent.display_name, admin_agent_path(h.agent) }
        column(:service) { |h| h.service_libelle }
        column(:active)
        column("") { |h| link_to I18n.t("active_admin.view"), admin_habilitation_path(h) }
      end
    end
  end

  form do |f|
    f.semantic_errors
    f.inputs do
      f.input :application, as: :select, collection: ApplicationRecord::APPLICATIONS, include_blank: false
      f.input :code
      f.input :libelle
    end
    f.actions
  end
end

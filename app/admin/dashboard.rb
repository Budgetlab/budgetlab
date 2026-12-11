# frozen_string_literal: true

ActiveAdmin.register_page "Dashboard" do
  menu priority: 0, label: proc { I18n.t("active_admin.dashboard") }

  content title: proc { I18n.t("active_admin.dashboard") } do
    columns do
      column do
        panel "Vue d'ensemble" do
          table_for [Agent, Habilitation, Role, Service] do
            column("Table") { |model| link_to model.model_name.human(count: 2), [:admin, model] }
            column("Enregistrements") { |model| model.count }
          end
        end
      end

      column do
        panel "Dernières connexions" do
          table_for Agent.where.not(last_sign_in_at: nil).order(last_sign_in_at: :desc).limit(10) do
            column(Agent.human_attribute_name(:email)) { |agent| link_to agent.email, admin_agent_path(agent) }
            column(Agent.human_attribute_name(:last_sign_in_at)) { |agent| l(agent.last_sign_in_at, format: :short) }
          end
        end
      end
    end
  end
end

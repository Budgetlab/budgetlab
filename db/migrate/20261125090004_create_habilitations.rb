# frozen_string_literal: true

class CreateHabilitations < ActiveRecord::Migration[8.1]
  def change
    create_table :habilitations do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :application, null: false
      t.references :role, null: false, foreign_key: true
      t.references :service, foreign_key: true # nullable (budgetlab n'a pas de service)
      t.boolean :gestionnaire, null: false, default: false
      t.bigint :granted_by_agent_id
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :habilitations, %i[agent_id application], unique: true
    add_foreign_key :habilitations, :agents, column: :granted_by_agent_id
  end
end

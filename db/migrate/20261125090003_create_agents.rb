# frozen_string_literal: true

class CreateAgents < ActiveRecord::Migration[8.1]
  def change
    create_table :agents do |t|
      t.string :proconnect_sub
      t.string :email, null: false
      t.string :status, null: false, default: "pending"
      t.string :given_name
      t.string :usual_name
      t.string :organization_label
      t.datetime :last_sign_in_at
      t.timestamps
    end
    add_index :agents, :email, unique: true
    add_index :agents, :proconnect_sub, unique: true, where: "proconnect_sub IS NOT NULL"
  end
end

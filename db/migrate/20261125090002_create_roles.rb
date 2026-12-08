# frozen_string_literal: true

class CreateRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.string :application, null: false
      t.string :code, null: false
      t.string :libelle, null: false
      t.timestamps
    end
    add_index :roles, %i[application code], unique: true
  end
end

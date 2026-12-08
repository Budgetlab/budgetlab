# frozen_string_literal: true

class CreateServices < ActiveRecord::Migration[8.1]
  def change
    create_table :services do |t|
      t.string :application, null: false
      t.string :libelle, null: false
      t.timestamps
    end
    add_index :services, %i[application libelle], unique: true
  end
end

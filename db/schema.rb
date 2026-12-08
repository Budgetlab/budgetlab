# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_25_090004) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "agents", force: :cascade do |t|
    t.string "proconnect_sub"
    t.string "email", null: false
    t.string "status", default: "pending", null: false
    t.string "given_name"
    t.string "usual_name"
    t.string "organization_label"
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_agents_on_email", unique: true
    t.index ["proconnect_sub"], name: "index_agents_on_proconnect_sub", unique: true, where: "(proconnect_sub IS NOT NULL)"
  end

  create_table "habilitations", force: :cascade do |t|
    t.bigint "agent_id", null: false
    t.string "application", null: false
    t.bigint "role_id", null: false
    t.bigint "service_id"
    t.boolean "gestionnaire", default: false, null: false
    t.bigint "granted_by_agent_id"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_id", "application"], name: "index_habilitations_on_agent_id_and_application", unique: true
    t.index ["agent_id"], name: "index_habilitations_on_agent_id"
    t.index ["role_id"], name: "index_habilitations_on_role_id"
    t.index ["service_id"], name: "index_habilitations_on_service_id"
  end

  create_table "roles", force: :cascade do |t|
    t.string "application", null: false
    t.string "code", null: false
    t.string "libelle", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["application", "code"], name: "index_roles_on_application_and_code", unique: true
  end

  create_table "services", force: :cascade do |t|
    t.string "application", null: false
    t.string "libelle", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["application", "libelle"], name: "index_services_on_application_and_libelle", unique: true
  end

  add_foreign_key "habilitations", "agents"
  add_foreign_key "habilitations", "agents", column: "granted_by_agent_id"
  add_foreign_key "habilitations", "roles"
  add_foreign_key "habilitations", "services"
end

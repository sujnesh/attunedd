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

ActiveRecord::Schema[8.1].define(version: 2026_02_23_081112) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "planned_sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.bigint "plan_id", null: false
    t.jsonb "session_json"
    t.string "session_type"
    t.datetime "updated_at", null: false
    t.index ["plan_id", "date"], name: "index_planned_sessions_on_plan_id_and_date"
    t.index ["plan_id"], name: "index_planned_sessions_on_plan_id"
  end

  create_table "plans", force: :cascade do |t|
    t.boolean "active", default: true
    t.datetime "created_at", null: false
    t.string "name"
    t.jsonb "plan_json"
    t.date "starts_on"
    t.integer "training_type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_plans_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "workout_preferences", force: :cascade do |t|
    t.text "constraints"
    t.datetime "created_at", null: false
    t.integer "days_per_week"
    t.integer "equipment"
    t.integer "experience_level"
    t.integer "primary_goal"
    t.integer "session_minutes"
    t.integer "training_type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_workout_preferences_on_user_id"
  end

  add_foreign_key "planned_sessions", "plans"
  add_foreign_key "plans", "users"
  add_foreign_key "workout_preferences", "users"
end

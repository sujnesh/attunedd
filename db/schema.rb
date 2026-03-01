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

ActiveRecord::Schema[8.1].define(version: 2026_03_01_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "custom_exercises", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "equipment_type", default: "other"
    t.string "movement_pattern", null: false
    t.string "name", null: false
    t.string "neural_load", default: "low"
    t.string "primary_muscle", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "name"], name: "index_custom_exercises_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_custom_exercises_on_user_id"
  end

  create_table "exercise_set_logs", force: :cascade do |t|
    t.string "block_name"
    t.boolean "cap_override", default: false, null: false
    t.datetime "created_at", null: false
    t.integer "exercise_index"
    t.string "exercise_name", null: false
    t.string "movement_pattern"
    t.string "muscle_group"
    t.integer "reps"
    t.float "rpe"
    t.integer "set_number", null: false
    t.float "stress_units", default: 0.0
    t.datetime "updated_at", null: false
    t.float "weight"
    t.bigint "workout_log_id", null: false
    t.index ["muscle_group"], name: "index_exercise_set_logs_on_muscle_group"
    t.index ["workout_log_id", "exercise_name", "set_number"], name: "idx_set_logs_on_workout_exercise_set"
    t.index ["workout_log_id"], name: "index_exercise_set_logs_on_workout_log_id"
  end

  create_table "mobile_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "device_id"
    t.string "event_id", null: false
    t.string "event_type", null: false
    t.jsonb "payload"
    t.datetime "processed_at"
    t.jsonb "response_snapshot"
    t.integer "sync_version"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id", "event_id"], name: "index_mobile_events_on_user_id_and_event_id", unique: true
    t.index ["user_id"], name: "index_mobile_events_on_user_id"
  end

  create_table "plan_adjustments", force: :cascade do |t|
    t.integer "adjustment_type", null: false
    t.datetime "applied_at"
    t.datetime "created_at", null: false
    t.jsonb "details_json", default: {}
    t.bigint "plan_id", null: false
    t.jsonb "previous_plan_json"
    t.datetime "updated_at", null: false
    t.date "week_of", null: false
    t.index ["plan_id", "week_of"], name: "index_plan_adjustments_on_plan_id_and_week_of"
    t.index ["plan_id"], name: "index_plan_adjustments_on_plan_id"
  end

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
    t.jsonb "custom_weekly_targets"
    t.string "name"
    t.jsonb "plan_json"
    t.date "starts_on"
    t.integer "training_type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_plans_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.integer "age"
    t.string "api_token"
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "gender"
    t.integer "height_cm"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "sync_version", default: 0, null: false
    t.datetime "token_expires_at"
    t.integer "training_mode", default: 0, null: false
    t.datetime "updated_at", null: false
    t.decimal "weight_kg", precision: 5, scale: 1
    t.index ["api_token"], name: "index_users_on_api_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "whoop_connections", force: :cascade do |t|
    t.text "access_token_ciphertext"
    t.datetime "access_token_expires_at"
    t.datetime "created_at", null: false
    t.datetime "last_synced_at"
    t.text "refresh_token_ciphertext"
    t.string "scopes"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "whoop_user_id"
    t.index ["user_id"], name: "index_whoop_connections_on_user_id", unique: true
  end

  create_table "whoop_cycles", force: :cascade do |t|
    t.integer "avg_hr"
    t.datetime "created_at", null: false
    t.datetime "end_at"
    t.decimal "hrv_rmssd_ms"
    t.decimal "kilojoule"
    t.integer "max_hr"
    t.jsonb "raw_json"
    t.integer "recovery_score"
    t.string "recovery_score_state"
    t.integer "resting_hr"
    t.decimal "skin_temp_c"
    t.decimal "spo2_pct"
    t.datetime "start_at"
    t.decimal "strain"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "whoop_id"
    t.index ["user_id", "whoop_id"], name: "index_whoop_cycles_on_user_id_and_whoop_id", unique: true
    t.index ["user_id"], name: "index_whoop_cycles_on_user_id"
  end

  create_table "whoop_sleeps", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "end_at"
    t.boolean "is_nap"
    t.jsonb "raw_json"
    t.decimal "respiratory_rate"
    t.decimal "sleep_consistency_pct"
    t.decimal "sleep_efficiency_pct"
    t.decimal "sleep_performance_pct"
    t.datetime "start_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "whoop_id"
    t.index ["user_id", "whoop_id"], name: "index_whoop_sleeps_on_user_id_and_whoop_id", unique: true
    t.index ["user_id"], name: "index_whoop_sleeps_on_user_id"
  end

  create_table "whoop_workouts", force: :cascade do |t|
    t.integer "avg_hr"
    t.datetime "created_at", null: false
    t.decimal "distance_m"
    t.datetime "end_at"
    t.decimal "kilojoule"
    t.integer "max_hr"
    t.jsonb "raw_json"
    t.string "sport_name"
    t.datetime "start_at"
    t.decimal "strain"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "whoop_id"
    t.jsonb "zone_durations"
    t.index ["user_id", "whoop_id"], name: "index_whoop_workouts_on_user_id_and_whoop_id", unique: true
    t.index ["user_id"], name: "index_whoop_workouts_on_user_id"
  end

  create_table "workout_logs", force: :cascade do |t|
    t.float "actual_stress", default: 0.0
    t.float "allowed_stress"
    t.string "band_before_completion"
    t.float "capacity_score"
    t.string "coaching_mode"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.string "mobile_local_id"
    t.integer "override_count_snapshot"
    t.boolean "override_flag", default: false, null: false
    t.text "override_reason"
    t.datetime "override_timestamp"
    t.string "override_type"
    t.bigint "planned_session_id"
    t.float "planned_stress"
    t.jsonb "policy_caps", default: {}
    t.jsonb "policy_penalties", default: []
    t.jsonb "policy_reasons", default: []
    t.integer "projected_adaptation_score"
    t.jsonb "raw_metrics", default: {}
    t.string "risk_band"
    t.integer "score_before_completion"
    t.integer "session_override_count", default: 0, null: false
    t.datetime "started_at", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["planned_session_id"], name: "index_workout_logs_on_planned_session_id"
    t.index ["user_id", "mobile_local_id"], name: "index_workout_logs_on_user_id_and_mobile_local_id", unique: true, where: "(mobile_local_id IS NOT NULL)"
    t.index ["user_id", "planned_session_id"], name: "index_workout_logs_on_user_id_and_planned_session_id"
    t.index ["user_id", "status"], name: "index_workout_logs_on_user_id_and_status"
    t.index ["user_id"], name: "index_workout_logs_on_user_id"
  end

  create_table "workout_preferences", force: :cascade do |t|
    t.text "constraints"
    t.datetime "created_at", null: false
    t.jsonb "current_lifts", default: {}
    t.integer "days_per_week"
    t.integer "equipment"
    t.integer "experience_level"
    t.integer "primary_goal"
    t.integer "session_minutes"
    t.text "training_history"
    t.integer "training_type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_workout_preferences_on_user_id"
  end

  add_foreign_key "custom_exercises", "users"
  add_foreign_key "exercise_set_logs", "workout_logs"
  add_foreign_key "mobile_events", "users"
  add_foreign_key "plan_adjustments", "plans"
  add_foreign_key "planned_sessions", "plans"
  add_foreign_key "plans", "users"
  add_foreign_key "whoop_connections", "users"
  add_foreign_key "whoop_cycles", "users"
  add_foreign_key "whoop_sleeps", "users"
  add_foreign_key "whoop_workouts", "users"
  add_foreign_key "workout_logs", "planned_sessions"
  add_foreign_key "workout_logs", "users"
  add_foreign_key "workout_preferences", "users"
end

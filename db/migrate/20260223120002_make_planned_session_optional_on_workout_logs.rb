class MakePlannedSessionOptionalOnWorkoutLogs < ActiveRecord::Migration[8.1]
  def change
    change_column_null :workout_logs, :planned_session_id, true
  end
end

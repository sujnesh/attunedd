user = User.find_or_create_by!(email: "demo@whoop.coach") do |u|
  u.password = "password123"
end

unless user.workout_preference
  user.create_workout_preference!(
    days_per_week: 4,
    training_type: :bodybuilding,
    session_minutes: 60,
    experience_level: :intermediate,
    equipment: :gym,
    primary_goal: :hypertrophy
  )
end

unless user.active_plan
  PlanGenerator.new(user).generate!
end

puts "Seeded demo user: demo@whoop.coach / password123"

Rails.application.routes.draw do
  devise_for :users, skip: [:sessions, :registrations, :passwords]

  namespace :api do
    post "auth/register", to: "auth#register"
    post "auth/login", to: "auth#login"
    post "auth/refresh", to: "auth#refresh"
    post "auth/forgot_password", to: "auth#forgot_password"
    post "auth/reset_password", to: "auth#reset_password"
    delete "auth/logout", to: "auth#logout"
    post "mobile/events", to: "mobile/events#create"
    post "interpret_input", to: "input_interpretation#create"
    resources :custom_exercises, only: [:create]
    resources :exercise_swaps, only: [:index]

    # Onboarding
    post "onboarding/preferences", to: "onboarding#create"

    # Profile
    get "profile", to: "profile#show"

    # Plans
    get "plans/current", to: "plans#current"

    # Workout history
    resources :workout_logs, only: [:index, :show]

    # Coaching
    get "coaching/today", to: "coaching#today"
    get "coaching/projections", to: "coaching#projections"

    # WHOOP
    get "whoop/authorize", to: "whoop_oauth#start"
    get "whoop/callback", to: "whoop_oauth#callback"
    delete "whoop", to: "whoop_oauth#disconnect"
    post "whoop/sync", to: "whoop_oauth#sync_now"
    get "whoop/recent", to: "whoop_oauth#recent"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end

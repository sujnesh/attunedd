Rails.application.routes.draw do
  devise_for :users

  authenticated :user do
    root "dashboard#show", as: :authenticated_root
  end

  root "landing#show"

  resource :onboarding, only: [:new, :create, :update], controller: "onboarding"
  resource :plan, only: [:show]
  resource :settings, only: [:show]

  # WHOOP OAuth
  get "auth/whoop", to: "whoop_oauth#start", as: :whoop_auth
  get "auth/whoop/callback", to: "whoop_oauth#callback", as: :whoop_callback
  delete "auth/whoop", to: "whoop_oauth#disconnect", as: :whoop_disconnect
  post "auth/whoop/sync", to: "whoop_oauth#sync_now", as: :whoop_sync

  resources :workout_logs, only: [:create, :show] do
    collection do
      post :override_rest
      post :start_free
    end
    member do
      patch :complete
      patch :abandon
    end
    resources :sets, only: [:create], controller: "workout_log_sets" do
      collection do
        post :parse
      end
    end
  end

  resources :custom_exercises, only: [:create]

  post :interpret_input, to: "input_interpretation#create"

  post "/mobile/events", to: "mobile/events#create"

  namespace :api do
    post "auth/register", to: "auth#register"
    post "auth/login", to: "auth#login"
    post "mobile/events", to: "mobile/events#create"
    post "interpret_input", to: "input_interpretation#create"
    resources :custom_exercises, only: [:create]
    resources :exercise_swaps, only: [:index]

    # WHOOP
    get "whoop/authorize", to: "whoop_oauth#start"
    get "whoop/callback", to: "whoop_oauth#callback"
    delete "whoop", to: "whoop_oauth#disconnect"
    post "whoop/sync", to: "whoop_oauth#sync_now"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end

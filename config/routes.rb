Rails.application.routes.draw do
  devise_for :users

  authenticated :user do
    root "dashboard#show", as: :authenticated_root
  end

  root "landing#show"

  resource :onboarding, only: [:new, :create], controller: "onboarding"
  resource :plan, only: [:show]
  resource :settings, only: [:show]

  get "up" => "rails/health#show", as: :rails_health_check
end

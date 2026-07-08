Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :uploads, only: [:create, :index]
    resources :members, only: [:index, :show, :update]
  end
end

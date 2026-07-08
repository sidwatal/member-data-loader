Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :uploads, only: [:create, :index]
    resources :members, only: [:index, :show, :update] do
      resources :conditions, only: [:create]
      resources :medications, only: [:create]
    end
    resources :conditions, only: [:destroy]
    resources :medications, only: [:destroy]
  end
end

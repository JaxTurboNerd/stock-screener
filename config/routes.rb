Rails.application.routes.draw do
  # Defined Routes:
  root to: "retirement_calculators#index" # Same as "/"
  get "ai_tool", to: "ai_tools#index", as: :ai_tool
  get "retirement_calculators", to: "retirement_calculators#index", as: :retirement_calculators
  get  "analysis",               to: "analysis#index",         as: :analysis
  post "analysis/analyze",       to: "analysis#analyze",       as: :analysis_analyze
  get  "analysis/ticker_search", to: "analysis#ticker_search", as: :analysis_ticker_search

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end

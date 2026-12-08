Rails.application.routes.draw do
  root "plans#show"

  get "plan", to: "plans#show", as: :plan

  # Legacy route kept for compatibility
  get "retirement_calculators", to: "retirement_calculators#index", as: :retirement_calculators

  get  "analysis",               to: "analysis#index",         as: :analysis
  post "analysis/analyze",       to: "analysis#analyze",       as: :analysis_analyze
  get  "analysis/ticker_search", to: "analysis#ticker_search", as: :analysis_ticker_search

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
end

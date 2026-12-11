class PlansController < ApplicationController
  def show
    @scenario = %w[base conservative optimistic].include?(params[:scenario]) ? params[:scenario] : "base"
    @overrides = {
      "nominal_return" => params[:nominal_return],
      "inflation" => params[:inflation],
      "retirement_age" => params[:retirement_age],
      "withdrawal_rate" => params[:withdrawal_rate]
    }.compact_blank
    @plan = Plan::DemoDataLoader.call(scenario: @scenario, overrides: @overrides)
    @summary = @plan.fetch("summary", {})
    @assumptions = @plan.dig("plan", "assumptions") || {}
    @accounts = @plan.dig("plan", "accounts") || []
    @milestones = @plan.fetch("milestones", [])
    @insights = @plan.fetch("insights", [])
    @net_worth_series = @plan.dig("series", "net_worth") || []
    @cash_flow_series = @plan.dig("series", "cash_flow") || {}
    @scenarios = @plan.dig("plan", "scenarios") || []
    @scenario_comparison = %w[base conservative optimistic].map do |id|
      p = Plan::DemoDataLoader.call(scenario: id, overrides: @overrides)
      s = p.fetch("summary", {})
      {
        "id" => id,
        "label" => p.dig("plan", "scenario_label") || id.capitalize,
        "success_rate" => s["success_rate"],
        "net_worth_at_retirement" => s["net_worth_at_retirement"],
        "net_worth_end" => s["net_worth_end"],
        "withdrawal_rate" => s["withdrawal_rate"],
        "worst_10pct_depletion_age" => s["worst_10pct_depletion_age"]
      }
    end

    @selected_year = selected_year
    @selected_cash_flow_year = nearest_cash_flow_year(@selected_year)
    @selected_cash_flow = @cash_flow_series[@selected_cash_flow_year.to_s] || { "inflows" => [], "outflows" => [], "totals" => {} }
    @selected_net_worth = @net_worth_series.find { |row| row["year"] == @selected_year } || @net_worth_series.first || {}
  end

  private

  def selected_year
    requested = params[:year].to_i
    years = (@plan.dig("series", "net_worth") || []).map { |row| row["year"] }
    return years.last if years.empty?

    years.include?(requested) ? requested : (years.include?(2026) ? 2026 : years.first)
  end

  def nearest_cash_flow_year(year)
    years = @cash_flow_series.keys.map(&:to_i).sort
    return year if years.empty?
    return year if years.include?(year)

    years.select { |y| y <= year }.last || years.first
  end
end

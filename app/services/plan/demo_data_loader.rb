require "json"

module Plan
  class DemoDataLoader
    LOCAL_PATH = Rails.root.join("config/demo/plan_demo.json")
    REMOTE_TIMEOUT_SECONDS = 5

    def self.call(scenario: "base", overrides: {})
      new(scenario: scenario, overrides: overrides).call
    end

    def call
      payload = remote_payload || local_payload
      normalize(apply_scenario(payload.deep_stringify_keys))
    end

    private

    def initialize(scenario: "base", overrides: {})
      requested = scenario.to_s.presence || "base"
      @scenario = %w[base conservative optimistic].include?(requested) ? requested : "base"
      @overrides = (overrides || {}).to_h.transform_keys(&:to_s)
    end

    def remote_payload
      url = ENV["RETIREMENT_DATA_URL"].to_s.strip
      return nil if url.empty?

      response = HTTParty.get(url, timeout: REMOTE_TIMEOUT_SECONDS)
      return nil unless response.success?

      JSON.parse(response.body)
    rescue StandardError => e
      Rails.logger.warn("Plan::DemoDataLoader remote fetch failed: #{e.class}: #{e.message}")
      nil
    end

    def local_payload
      JSON.parse(File.read(LOCAL_PATH))
    end

    def normalize(payload)
      payload.deep_stringify_keys
    end

    def apply_scenario(payload)
      scenarios = {
        "base" => { "label" => "Base", "return_shift" => 0.0, "inflation_shift" => 0.0, "spending_shift" => 0.0 },
        "conservative" => { "label" => "Conservative", "return_shift" => -0.015, "inflation_shift" => 0.005, "spending_shift" => 0.05 },
        "optimistic" => { "label" => "Optimistic", "return_shift" => 0.01, "inflation_shift" => -0.002, "spending_shift" => -0.03 }
      }
      key = scenarios.key?(@scenario) ? @scenario : "base"
      config = scenarios[key]
      payload["plan"] ||= {}
      payload["plan"]["scenario"] = key
      payload["plan"]["scenario_label"] = config["label"]
      payload["plan"]["scenarios"] = scenarios.map { |id, c| { "id" => id, "label" => c["label"] } }

      assumptions = (payload["plan"]["assumptions"] || {}).dup
      assumptions["nominal_return"] = ((assumptions["nominal_return"] || 0.065) + config["return_shift"]).round(4)
      assumptions["inflation"] = ((assumptions["inflation"] || 0.028) + config["inflation_shift"]).round(4)
      assumptions["annual_spending_retirement_today"] = ((assumptions["annual_spending_retirement_today"] || 110000) * (1 + config["spending_shift"])).round
      apply_overrides(assumptions, payload)
      payload["plan"]["assumptions"] = assumptions

      payload["series"] ||= {}
      series = (payload.dig("series", "net_worth") || []).map { |row| adjust_net_worth_row(row, key, assumptions) }
      payload["series"]["net_worth"] = series

      payload["summary"] = build_summary(payload, series, key, config)
      payload["insights"] = build_insights(payload)
      payload["series"]["cash_flow"] = adjust_cash_flow(payload.dig("series", "cash_flow") || {}, key, assumptions)
      payload
    end

    def apply_overrides(assumptions, payload)
      nr = parse_percent(@overrides["nominal_return"])
      assumptions["nominal_return"] = nr.clamp(0.0, 0.2).round(4) unless nr.nil?

      inf = parse_percent(@overrides["inflation"])
      assumptions["inflation"] = inf.clamp(0.0, 0.15).round(4) unless inf.nil?

      wr = parse_percent(@overrides["withdrawal_rate"])
      wr = 0.04 if wr.nil?
      assumptions["withdrawal_rate"] = wr.clamp(0.01, 0.1).round(4)
      assumptions["withdrawal_rule"] = if (@overrides["withdrawal_rate"].nil? || @overrides["withdrawal_rate"].to_s.strip == "")
        "4% rule"
      else
        "Custom #{(assumptions["withdrawal_rate"] * 100).round(2)}%"
      end

      if @overrides.key?("retirement_age") && @overrides["retirement_age"].to_s != ""
        age = @overrides["retirement_age"].to_i.clamp(50, 80)
        assumptions["retirement_age"] = age

        milestones = payload["milestones"] || []
        retire = milestones.find { |m| m["label"].to_s.downcase.include?("retire") } || {}
        base_age = (retire["age"] || 65).to_i
        base_retirement_year = (retire["year"] || 2053).to_i
        delta = age - base_age
        retirement_year = base_retirement_year + delta
        assumptions["retirement_year"] = retirement_year

        payload["milestones"] = milestones.map do |m|
          label = m["label"].to_s.downcase
          if label.include?("retire")
            m.merge("year" => retirement_year, "age" => age)
          elsif label.include?("social security")
            base_ss_age = (m["age"] || assumptions["social_security_start_age"] || 67).to_i
            base_ss_year = (m["year"] || (base_retirement_year + (base_ss_age - base_age))).to_i
            m.merge("year" => base_ss_year + delta, "age" => base_ss_age)
          else
            m
          end
        end
      end
    end

    def parse_percent(value)
      return nil if value.nil? || value.to_s.strip == ""
      v = value.to_f
      v = v / 100.0 if v > 1
      v
    end

    def adjust_net_worth_row(row, key, assumptions)
      year = row["year"].to_i
      t = [year - 2026, 0].max
      base_factor = case key
      when "conservative" then (1 - (t * 0.0035))
      when "optimistic" then (1 + (t * 0.0028))
      else 1.0
      end
      nominal = (assumptions["nominal_return"] || 0.065).to_f
      inflation = (assumptions["inflation"] || 0.028).to_f
      retirement_age = (assumptions["retirement_age"] || 65).to_i
      retirement_year = (assumptions["retirement_year"] || 2053).to_i
      default_nominal = 0.065
      default_inflation = 0.028
      default_retirement_age = 65

      # only perturb when user assumptions differ from defaults
      real_delta = (nominal - inflation) - (default_nominal - default_inflation)
      retire_delta_years = retirement_age - default_retirement_age
      drift = real_delta * t * 0.12
      retire_shift = retire_delta_years * 0.0025 * t / 10.0
      factor = base_factor * (1 + drift + retire_shift)
      # retirement-age impact around retirement: retiring later boosts near-retirement balances
      if year >= (retirement_year - 2)
        factor *= (1 + (retire_delta_years * 0.015))
      end
      factor = [[factor, 0.45].max, 1.9].min

      out = row.dup
      %w[assets net p10 p50 p90].each do |k|
        next unless out[k]
        val = (out[k].to_f * factor).round
        val = 0 if k == "p10" && factor < 0.75 && year >= 2065 && val < 100000
        out[k] = val
      end
      out
    end

    def adjust_cash_flow(cash_flow, key, assumptions)
      mult = case key
      when "conservative" then 1.05
      when "optimistic" then 0.97
      else 1.0
      end
      # spending responds slightly to inflation override
      inflation = (assumptions["inflation"] || 0.028).to_f
      mult *= (1 + ((inflation - 0.028) * 0.8))
      out = {}
      cash_flow.each do |year, data|
        d = JSON.parse(JSON.generate(data))
        (d["outflows"] || []).each do |item|
          if item["label"].to_s =~ /Spend|Health|Living|Travel|Housing|Medicare/i
            item["value"] = (item["value"].to_f * mult).round
          end
        end
        totals = d["totals"] || {}
        if totals["spending"]
          totals["spending"] = (d["outflows"] || []).select { |i| i["label"].to_s =~ /Spend|Health|Living|Travel|Housing|Medicare/i }.sum { |i| i["value"].to_f }.round
          totals["outflow"] = (d["outflows"] || []).sum { |i| i["value"].to_f }.round
          totals["surplus"] = (totals["inflow"].to_f - totals["outflow"].to_f).round if totals["inflow"]
          totals["savings"] = totals["surplus"] if totals["savings"]
        end
        d["totals"] = totals
        out[year] = d
      end
      out
    end

    def build_summary(payload, series, key, config)
      base = (payload["summary"] || {}).dup
      assumptions = payload.dig("plan", "assumptions") || {}
      current_age = (payload.dig("plan", "current_age") || 38).to_i
      retirement_age = (assumptions["retirement_age"] || 65).to_i
      retire_milestone = (payload["milestones"] || []).find { |m| m["label"].to_s.downcase.include?("retire") } || {}
      retirement_year = (assumptions["retirement_year"] || retire_milestone["year"] || ((payload.dig("plan","start_year") || 2026).to_i + (retirement_age - 38))).to_i
      at_ret = series.find { |r| r["year"] == retirement_year } || series.min_by { |r| (r["year"].to_i - retirement_year).abs } || series.last || {}
      last = series.last || {}

      success = case key
      when "conservative" then 0.74
      when "optimistic" then 0.95
      else (base["success_rate"] || 0.88)
      end
      real = (assumptions["nominal_return"] || 0.065).to_f - (assumptions["inflation"] || 0.028).to_f
      real_delta = real - (0.065 - 0.028)
      retire_delta = retirement_age - 65
      success += (real_delta * 1.2)
      success += (retire_delta * 0.004)
      net_at_ret = at_ret["net"].to_f
      custom_wr_param = @overrides["withdrawal_rate"]
      default_wr = (assumptions["withdrawal_rate"].presence || 0.04).to_f
      if custom_wr_param.present?
        withdrawal = default_wr
        spending = (net_at_ret * withdrawal).round
      else
        # default/reset behavior: 4.00% withdrawal rule
        withdrawal = 0.04
        spending = net_at_ret > 0 ? (net_at_ret * withdrawal).round : (assumptions["annual_spending_retirement_today"] || base["annual_spending_retirement"] || 110000).to_f
      end
      assumptions["withdrawal_rate"] = withdrawal
      assumptions["annual_spending_retirement_today"] = spending
      assumptions["withdrawal_rule"] = "4% rule" unless custom_wr_param.present?

      wr_target = withdrawal.to_f
      if wr_target > 0
        success += ((0.04 - wr_target) * 2.0)
      end
      success = [[success, 0.05].max, 0.99].min.round(2)

      depletion = case key
      when "conservative" then 79
      when "optimistic" then 96
      else (base["worst_10pct_depletion_age"] || 83)
      end
      depletion = (depletion + (real_delta * 60) + retire_delta).round
      depletion -= ((wr_target - 0.04) * 120).round if wr_target > 0
      depletion = depletion.clamp(60, 99)
      custom_wr = @overrides["withdrawal_rate"].present?
      funds_last = if key == "base" && real_delta.abs < 0.0001 && retire_delta == 0 && !custom_wr
        (base["funds_last_to_age"] || 95)
      elsif success >= 0.9
        [last["age"] || 95, 95].min
      elsif success >= 0.8
        [[depletion + 10, 95].min, depletion].max
      else
        [depletion, (last["age"] || 95)].min
      end

      net_at_ret_val = at_ret["net"] || base["net_worth_at_retirement"]
      net_end_val = last["net"] || base["net_worth_end"]
      custom_wr = @overrides["withdrawal_rate"].present?
      if key == "base" && real_delta.abs < 0.0001 && retire_delta == 0 && !custom_wr
        net_at_ret_val = base["net_worth_at_retirement"] if base["net_worth_at_retirement"]
        net_end_val = base["net_worth_end"] if base["net_worth_end"]
        depletion = base["worst_10pct_depletion_age"] if base["worst_10pct_depletion_age"]
        success = base["success_rate"] if base["success_rate"]
        funds_last = base["funds_last_to_age"] if base["funds_last_to_age"]
        # default withdrawal rule is explicitly 4.00%
        withdrawal = 0.04
        spending = (net_at_ret_val.to_f * withdrawal).round if net_at_ret_val
        assumptions["withdrawal_rate"] = withdrawal
        assumptions["withdrawal_rule"] = "4% rule"
        assumptions["annual_spending_retirement_today"] = spending if spending
      end
      base.merge(
        "success_rate" => success,
        "success_label" => success >= 0.85 ? "Good" : (success >= 0.7 ? "Caution" : "At risk"),
        "net_worth_at_retirement" => net_at_ret_val,
        "net_worth_end" => net_end_val,
        "annual_spending_retirement" => spending.round,
        "withdrawal_rate" => withdrawal,
        "worst_10pct_depletion_age" => depletion,
        "funds_last_to_age" => funds_last,
        "retirement_age" => retirement_age,
        "years_to_retirement" => [retirement_age - current_age, 0].max,
        "spending_coverage_ratio" => case key when "conservative" then 0.95 when "optimistic" then 1.08 else (base["spending_coverage_ratio"] || 1.02) end
      )
    end

    def build_insights(payload)
      summary = payload["summary"] || {}
      assumptions = payload.dig("plan","assumptions") || {}
      insights = []
      wr = summary["withdrawal_rate"].to_f
      if wr > 0.04
        insights << { "severity" => "warning", "title" => "Withdrawal rate above 4%", "message" => "Initial withdrawal rate is #{(wr*100).round(1)}%, above the common 4% benchmark.", "year" => 2053 }
      elsif wr > 0
        insights << { "severity" => "warning", "title" => "Withdrawal rate near 4% guideline", "message" => "Initial withdrawal rate is #{(wr*100).round(1)}%, close to the common 4% rule benchmark.", "year" => 2053 }
      end
      sr = summary["savings_rate"].to_f
      if sr >= 0.2
        insights << { "severity" => "positive", "title" => "Strong savings rate", "message" => "Saving about #{(sr*100).round(0)}% of gross income supports long-term plan health.", "year" => 2026 }
      else
        insights << { "severity" => "warning", "title" => "Savings rate could improve", "message" => "Savings rate is #{(sr*100).round(0)}%. Consider targeting 15-20%+.", "year" => 2026 }
      end
      success = summary["success_rate"].to_f
      if success < 0.8
        insights << { "severity" => "warning", "title" => "Plan success below comfort target", "message" => "Success probability is #{(success*100).round(0)}%. Consider lower spending, later retirement, or higher savings.", "year" => 2026 }
      else
        insights << { "severity" => "positive", "title" => "Plan success is on track", "message" => "Success probability is #{(success*100).round(0)}% under current assumptions.", "year" => 2026 }
      end
      depletion = summary["worst_10pct_depletion_age"]
      if depletion && depletion.to_i < 90
        insights << { "severity" => "warning", "title" => "Downside market risk", "message" => "In the worst 10% of outcomes, funds are depleted around age #{depletion}.", "year" => 2071 }
      end
      ss_age = assumptions["social_security_start_age"]
      if ss_age
        insights << { "severity" => "info", "title" => "Social Security starts at age #{ss_age}", "message" => "Benefit income begins at age #{ss_age} and can improve spending coverage after retirement.", "year" => 2026 + (ss_age.to_i - (payload.dig("plan","current_age") || 38).to_i) }
      end
      insights.first(4)
    end
  end
end

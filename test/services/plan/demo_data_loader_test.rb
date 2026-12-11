require "test_helper"

class Plan::DemoDataLoaderTest < ActiveSupport::TestCase
  setup do
    @original_get = HTTParty.method(:get)
  end

  teardown do
    HTTParty.define_singleton_method(:get, @original_get)
    ENV.delete("RETIREMENT_DATA_URL")
  end

  test "loads local demo payload by default" do
    ENV.delete("RETIREMENT_DATA_URL")

    payload = Plan::DemoDataLoader.call

    assert_equal "Smith Household Demo", payload.dig("plan", "name")
    assert_equal 2_400_000, payload.dig("summary", "net_worth_at_retirement")
    assert_in_delta 0.04, payload.dig("summary", "withdrawal_rate"), 0.001
    assert payload.dig("series", "net_worth").is_a?(Array)
  end

  test "falls back to local payload when remote fetch fails" do
    ENV["RETIREMENT_DATA_URL"] = "https://example.invalid/plan.json"
    HTTParty.define_singleton_method(:get) { |*_args, **_kwargs| raise StandardError, "boom" }

    payload = Plan::DemoDataLoader.call

    assert_equal "Smith Household Demo", payload.dig("plan", "name")
  end

  test "uses remote payload when available" do
    ENV["RETIREMENT_DATA_URL"] = "https://example.invalid/plan.json"
    response = Object.new
    response.define_singleton_method(:success?) { true }
    response.define_singleton_method(:body) do
      '{"plan":{"name":"Remote Plan"},"summary":{},"series":{"net_worth":[],"cash_flow":{}}}'
    end
    HTTParty.define_singleton_method(:get) { |*_args, **_kwargs| response }

    payload = Plan::DemoDataLoader.call

    assert_equal "Remote Plan", payload.dig("plan", "name")
  end

  test "applies user assumption overrides" do
    payload = Plan::DemoDataLoader.call(
      scenario: "base",
      overrides: { "nominal_return" => "8", "inflation" => "3", "retirement_age" => "67", "withdrawal_rate" => "3.5" }
    )

    assert_in_delta 0.08, payload.dig("plan", "assumptions", "nominal_return"), 0.001
    assert_in_delta 0.03, payload.dig("plan", "assumptions", "inflation"), 0.001
    assert_equal 67, payload.dig("plan", "assumptions", "retirement_age")
    assert_equal 67, payload.dig("summary", "retirement_age")
    assert_in_delta 0.035, payload.dig("summary", "withdrawal_rate"), 0.001
    assert_equal 2055, payload["milestones"].find { |m| m["label"].to_s.include?("Retirement") }["year"]
  end
end

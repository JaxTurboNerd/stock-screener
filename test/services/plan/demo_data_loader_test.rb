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
end

require "test_helper"

class PlansControllerTest < ActionDispatch::IntegrationTest
  test "shows plan overview" do
    get plan_url
    assert_response :success
    assert_includes response.body, "Plan Overview"
    assert_includes response.body, "Smith Household"
    assert_includes response.body, "Net Worth Projection"
    assert_includes response.body, "Scenario Compare"
    assert_select "input[name='withdrawal_rate'][value='4.0']"
  end

  test "root routes to plan overview" do
    get root_url
    assert_response :success
    assert_includes response.body, "Plan Overview"
  end

  test "supports scenario selection" do
    get plan_url, params: { scenario: "conservative" }
    assert_response :success
    assert_includes response.body, "Conservative"
    assert_includes response.body, "Active: Conservative"
  end

  test "accepts assumption overrides" do
    get plan_url, params: { scenario: "base", nominal_return: "7.5", inflation: "2.5", retirement_age: "67", withdrawal_rate: "3.5" }
    assert_response :success
    assert_includes response.body, "7.5"
    assert_includes response.body, "2.5"
    assert_select "input[name='retirement_age'][value='67']"
    assert_select "input[name='withdrawal_rate'][value='3.5']"
  end
end

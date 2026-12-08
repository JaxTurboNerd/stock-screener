require "test_helper"

class PlansControllerTest < ActionDispatch::IntegrationTest
  test "shows plan overview" do
    get plan_url
    assert_response :success
    assert_includes response.body, "Plan Overview"
    assert_includes response.body, "Smith Household"
    assert_includes response.body, "Net Worth Projection"
  end

  test "root routes to plan overview" do
    get root_url
    assert_response :success
    assert_includes response.body, "Plan Overview"
  end
end

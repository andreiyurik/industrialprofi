require "test_helper"

class IncidentsSwitchboardTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("uzo-i-chaynik") }

  test "the drawing shows no reading and hides where the new neutral lands at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.sb.sb--tripping"
      assert_select ".sb-lid"
      assert_select ".sb-cover", 3
      assert_select ".sb-lever--down"
      assert_select ".np-chip", 0
      assert_select ".sb-traced, .sb-moved, .sb-tray, .sb-found, .sb-fixed, .sb-flow, .sb-steam, .sb-gone", 0
      assert_select "path[d*='V424']", 0
      label = css_select("svg.station__art").first["aria-label"]
      assert_not_includes label, @incident.t("checks.neutral.tag", locale:)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a pending prediction keeps the reading off the drawing" do
    get incident_path(@incident, steps: %w[clamp])

    assert_select ".np-chip, .sb-jaw, .sb-steam", 0
  end

  test "the clamp reading boils the kettle and leaves the board cover on" do
    get incident_path(@incident, steps: %w[clamp clamp:zero])

    assert_select ".np-chip text", text: @incident.t("checks.clamp.tag")
    assert_select ".sb-jaw"
    assert_select ".sb-steam"
    assert_select ".sb-lid"
    assert_select ".sb-lever--down, .sb-found", 0
  end

  test "each reading appears as a chip and only tracing the cores lifts the cover" do
    { %w[button] => "button", %w[tester tester:ma22] => "tester", %w[swap_rcd] => "swap_rcd",
      %w[megger megger:high] => "megger", %w[socket] => "socket", %w[neutral] => "neutral" }.each do |steps, key|
      get incident_path(@incident, steps:)

      assert_select ".np-chip", 1
      assert_select ".np-chip text", text: @incident.t("checks.#{key}.tag")
      assert_select ".sb-lid", key == "neutral" ? 0 : 1
      assert_select ".sb-cover", key == "neutral" ? 0 : 3
      assert_select ".sb-found", 0
    end
  end

  test "solving moves the neutral to the RCD bar and the kettle boils" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[clamp clamp:zero neutral bypass_neutral])

      assert_select ".sb-moved"
      assert_select ".sb-cover", 0
      assert_select ".sb-found"
      assert_select ".sb-fixed"
      assert_select ".sb-flow", 2
      assert_select ".sb-steam"
      assert_select ".sb-lever--down, .sb-dark, .sb-traced", 0
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "failed endings keep the wiring covered and mark no cause" do
    %i[ru en].each do |locale|
      [ %w[breaker], %w[swap_rcd megger megger:high tester tester:ma22 socket] ].each do |steps|
        get incident_path(@incident, locale:, steps:)

        assert_select ".sb-lid"
        assert_select ".sb-cover", 3
        assert_select ".sb-found, .sb-fixed, .sb-traced, .sb-moved, .sb-tray", 0
        assert_select "path[d*='V424']", 0
        label = css_select("svg.station__art").first["aria-label"]
        assert_not_includes label, @incident.t("checks.neutral.tag", locale:)
        assert_no_match(/translation missing/i, response.body)
      end
    end
  end

  test "a neutral reading stays in a failed ending without a mark" do
    get incident_path(@incident, steps: %w[neutral breaker])

    assert_select ".np-chip text", text: @incident.t("checks.neutral.tag")
    assert_select ".sb-traced"
    assert_select ".sb-cover, .sb-found", 0
  end

  test "the breaker ending removes the RCD" do
    get incident_path(@incident, steps: %w[breaker])

    assert_select ".sb-gone"
    assert_select ".sb-module--swapped"
    assert_select ".sb-steam"
    assert_select "text.sb-alarm", text: @incident.t("scene.no_rcd")
    assert_select ".sb-lever--rcd", 0
  end

  test "running out of time leaves the kitchen off" do
    get incident_path(@incident, steps: %w[swap_rcd megger megger:high tester tester:ma22 socket])

    assert_select ".sb-bubble__text", text: @incident.t("scene.bell")
    assert_select ".sb-lever--down"
    assert_select ".sb-steam", 0
  end
end

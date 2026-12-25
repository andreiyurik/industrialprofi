require "test_helper"

class IncidentsHeatingTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("poslednyaya-batareya") }

  test "the drawing shows no reading and no flow split at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.ht"
      assert_select ".np-chip", 0
      assert_select ".ht-cap", 5
      assert_select ".ht-turned, .ht-surge, .ht-board, .ht-bar, .ht-spray, .ht-puddle", 0
      assert_select ".ht-radiator--cool", 1
      label = css_select("svg.station__art").first["aria-label"]
      assert_equal @incident.t("scene.alt", locale:), label
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a reading appears on the drawing only after its check" do
    { %w[first] => %w[first.tag], %w[last] => %w[last.tag], %w[surface] => %w[surface.tag], %w[valves] => %w[valves.tag],
      %w[bleed bleed:water] => %w[bleed.tag], %w[speed speed:slightly] => %w[speed.tag speed.tag_radiator_last],
      %w[close close:hot] => %w[close.tag close.tag_radiator_last] }.each do |steps, keys|
      get incident_path(@incident, steps:)

      assert_select ".np-chip", keys.size
      keys.each { assert_select ".np-chip text", text: @incident.t("checks.#{it}") }
      assert_select ".ht-board, .ht-surge", 0
    end
  end

  test "a check waiting for a prediction shows nothing" do
    %w[bleed speed close].each do |step|
      get incident_path(@incident, steps: [ step ])

      assert_select ".np-chip, .ht-drop, .ht-turned", 0
    end
  end

  test "solving closes the near valves and warms the last radiator" do
    get incident_path(@incident, steps: %w[close close:hot unbalanced])

    assert_select ".ht--repaired .ht-fill"
    assert_select ".ht-turned", 4
    assert_select ".ht-cap", 1
    assert_select ".ht-bar--after", 5
  end

  test "taking the screw out floods the floor without naming the cause" do
    get incident_path(@incident, steps: %w[unscrew])

    assert_select ".ht--flooded .ht-puddle"
    assert_select ".ht-spray"
    assert_select ".ht-screw--fallen"
    assert_select ".ht-board, .ht-surge", 0
  end

  test "failed endings keep the cause out of the drawing" do
    { "late" => %w[speed speed:slightly close close:hot valves first last surface], "flooded" => %w[unscrew] }.each do |state, steps|
      %i[ru en].each do |locale|
        get incident_path(@incident, locale:, steps:)

        assert_select ".ht-radiator--cool", 1
        assert_select ".ht-board, .ht-bar, .ht-surge, .ht-fill", 0
        label = css_select("svg.station__art").first["aria-label"]
        assert_equal "#{@incident.t("scene.alt", locale:)} #{@incident.t("scene.#{state}", locale:)}", label
        assert_no_match(/translation missing/i, response.body)
      end
    end
  end
end

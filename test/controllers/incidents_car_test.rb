require "test_helper"

class IncidentsCarTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("utrom-ne-zavoditsya") }

  test "the drawing shows no reading, no extra wire and no amplifier at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.cr"
      assert_select ".np-chip", 0
      assert_select ".cr-extra, .cr-holder, .cr-amp, .cr-bubble, .cr-jumper, .cr-box, .cr-remote, .cr-probe, .cr-meter, .cr--running", 0
      label = css_select("svg.station__art").first["aria-label"]
      assert_no_match(/усилител|перемычк|магнитол|REM|amplifier|jumper|head unit/i, label)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a reading appears on the drawing only after its check" do
    {
      "tester" => %w[tester], "running" => %w[running], "starter" => %w[starter], "current" => %w[current current:a14],
      "fuses" => %w[fuses], "extrafuse" => %w[extrafuse], "rem" => %w[rem rem:v12]
    }.each do |key, steps|
      get incident_path(@incident, steps:)

      assert_select ".np-chip text", text: @incident.t("checks.#{key}.tag")
      assert_select ".np-chip", 1
      assert_select ".cr-extra", key == "extrafuse" ? 1 : 0
      assert_select ".cr-amp", key == "rem" ? 1 : 0
      assert_select ".cr-jumper", key == "rem" ? 1 : 0
    end
  end

  test "a predicted check keeps the drawing silent until the prediction" do
    %w[current rem].each do |key|
      get incident_path(@incident, steps: [ key ])

      assert_select ".np-chip, .cr-amp, .cr-meter, .cr-jumper, .cr-bubble", 0
    end
  end

  test "solving rewires REM to the head unit and starts the car" do
    get incident_path(@incident, steps: %w[extrafuse rem rem:v12 amplifier])

    assert_select ".cr--running .cr-remote"
    assert_select ".cr-beam, .cr-exhaust", 2
    assert_select ".cr-jumper, .cr-led--on, .cr-click", 0
    assert_select ".np-chip text", text: @incident.t("scene.rem_off")
  end

  test "pulling the terminal darkens the dashboard and leaves the cause hidden" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[unplug])

      assert_select ".cr--broke .cr-dash"
      assert_select ".np-chip text", text: @incident.t("checks.unplug.tag", locale:)
      assert_select ".cr-amp, .cr-jumper, .cr-extra, .cr--running", 0
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "running out of time leaves the car and keeps the cause hidden" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[starter current current:a14 battery module alternator starter_motor fuses running tester])

      assert_select ".cr-owner"
      assert_select ".cr-amp, .cr-bubble, .cr-jumper, .cr-box, .cr-led, .cr-extra, .cr-holder, .cr--running", 0
      label = css_select("svg.station__art").first["aria-label"]
      assert_no_match(/усилител|перемычк|магнитол|REM|amplifier|jumper|head unit/i, label)
    end
  end

  test "a failed ending keeps what the player has already read" do
    get incident_path(@incident, steps: %w[extrafuse rem rem:v12 unplug])

    assert_select ".cr-extra"
    assert_select ".cr-jumper"
    assert_select ".cr-dash"
    assert_select ".np-chip text", text: @incident.t("checks.rem.tag")
  end
end

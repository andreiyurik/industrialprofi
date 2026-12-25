require "test_helper"

class IncidentsPumpsTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("nasos-stoit") }

  test "the drawing shows no reading and no break at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.np"
      assert_select ".np-chip", 0
      assert_select ".np-led--unknown", 7
      assert_select ".np-plate--marked", 0
      assert_select ".np-name--quiet", 6
      assert_select ".np-led--on, .np-led--off, .np-contact", 0
      assert_select ".np-found, .np-jumper, .np-sleeve, .st-fault, .np-flow, .np--running", 0
      label = css_select("svg.station__art").first["aria-label"]
      @incident.checks.reject(&:dangerous).each { assert_not_includes label, @incident.t("checks.#{it.key}.heard", locale:) }
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a reading appears on the drawing only after its check" do
    { "lt1" => "lt1", "output" => "output", "coil" => "coil", "terminal" => "terminal", "button" => "button", "module" => "module" }.each do |step, key|
      get incident_path(@incident, steps: [ step ])

      assert_select ".np-chip text", text: @incident.t("checks.#{key}.tag")
      assert_select ".np-chip", step == "button" ? 2 : 1
      assert_select ".np-found, .st-fault", 0
    end
  end

  test "the input indicators stay neutral until they are looked at" do
    get incident_path(@incident, steps: %w[terminal])
    assert_select ".np-led--unknown", 7

    get incident_path(@incident, steps: %w[inputs])
    assert_select ".np-led--unknown", 1
    assert_select ".np-led--on", 2
    assert_select ".np-led--off", 4
  end

  test "the break appears once the callout is over, repaired when solved" do
    get incident_path(@incident, steps: %w[inputs terminal button broken_wire])
    assert_select ".np--running .np-sleeve"
    assert_select ".np-impeller--on", 1
    assert_select "text.np-alarm", text: @incident.t("scene.was_break")
    assert_select ".np-jumper", 0

    get incident_path(@incident, steps: %w[module lt1 coil output])
    assert_select ".st-fault"
    assert_select "text.np-alarm", text: @incident.t("scene.break")
    assert_select ".np--running, .np-water", 0
  end

  test "the jumper ending runs the pump with the stop button out of service" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[jumper])

      assert_select ".np--running .np-jumper"
      assert_select ".np-impeller--on", 1
      assert_select "text.np-alarm", text: @incident.t("scene.dead", locale:)
      assert_select ".np-sleeve", 0
      assert_no_match(/translation missing/i, response.body)
    end
  end
end

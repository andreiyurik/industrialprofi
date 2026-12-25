require "test_helper"

class IncidentsWeldTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("treshchina-nautro") }

  test "the drawing shows neither the crack nor any reading at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.wd .wd-circle"
      assert_select ".np-chip", 0
      assert_select ".wd-crack, .wd-lens, .wd-penetrant, .wd-mat, .wd-paint, .wd-new, .wd-car, .wd-glow", 0
      assert_no_match(/225|preheat|подогрев/i, css_select("svg.station__art").first.to_s)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "the crack is drawn only after its prediction is made" do
    get incident_path(@incident, steps: %w[crack])
    assert_select ".wd-crack, .wd-lens, .np-chip", 0

    get incident_path(@incident, steps: %w[crack crack:middle])
    assert_select ".wd-lens .wd-crack"
    assert_select ".np-chip text", text: @incident.t("checks.crack.tag")
  end

  test "the penetrant line does not give away where the crack runs" do
    get incident_path(@incident, steps: %w[penetrant])

    assert_select ".np-chip text", text: @incident.t("checks.penetrant.tag")
    assert_select ".wd-penetrant, .wd-crack", 0
  end

  test "a reading appears on the drawing only after its check" do
    { %w[certificate] => [], %w[certificate certificate:heat] => %w[certificate], %w[preheat] => %w[preheat],
      %w[electrodes] => %w[electrodes], %w[current] => %w[current], %w[hardness hardness:same] => %w[hardness] }.each do |steps, keys|
      get incident_path(@incident, steps:)

      assert_select ".np-chip", keys.size
      keys.each { assert_select ".np-chip text", text: @incident.t("checks.#{it}.tag") }
    end
  end

  test "the solved ending preheats and rewelds the part" do
    get incident_path(@incident, steps: %w[certificate certificate:chemistry preheat cold_crack])

    assert_select ".wd--solved .wd-glow"
    assert_select ".wd-fresh"
    assert_select ".np-chip text", text: @incident.t("scene.preheated")
    assert_select ".wd-crack:not(.wd-crack--big), .wd-circle, .wd-paint", 0
  end

  test "welding over the crack paints it and opens a new one without naming the cause" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[cover])

      assert_select ".wd--painted .wd-paint"
      assert_select ".wd-new"
      assert_select ".wd-trolley"
      assert_select ".np-chip", 1
      assert_select ".wd-old, .wd-lens, .wd-mat, .wd-glow", 0
      assert_no_cause_on_drawing
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "running out of time brings the customer and keeps to the readings taken" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[penetrant hardness hardness:same])

      assert_select ".wd-car"
      assert_select ".wd-circle"
      assert_select ".np-chip", 2
      assert_select ".wd-crack, .wd-lens, .wd-penetrant, .wd-mat, .wd-glow", 0
      assert_no_cause_on_drawing
    end
  end

  test "a crack already looked at stays on the drawing after time runs out" do
    get incident_path(@incident, steps: %w[crack crack:toe penetrant hardness hardness:same])

    assert_select ".wd-lens .wd-crack"
    assert_select ".wd-penetrant"
    assert_select ".wd-circle", 0
  end

  private
    def assert_no_cause_on_drawing
      assert_no_match(/225|preheat|подогрев/i, css_select("svg.station__art").first.to_s)
    end
end

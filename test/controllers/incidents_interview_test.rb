require "test_helper"

class IncidentsInterviewTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("polosy-na-video") }

  test "the drawing shows the bands and no reading or cause at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.iv .iv-bands"
      assert_select ".np-chip, .iv-inset, .iv-speech, .iv--window", 0
      markup = css_select("svg.station__art").first.to_s
      assert_no_match(%r{1/\d|1[.,]67}, markup)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a reading appears on the drawing only once it is read" do
    { %w[settings] => "settings", %w[window window:gone] => "window", %w[fast fast:stronger] => "fast",
      %w[safe safe:gone] => "safe", %w[second] => "second", %w[lens] => "lens" }.each do |steps, key|
      get incident_path(@incident, steps:)

      assert_select ".np-chip", 1
      assert_select ".np-chip text", text: /#{Regexp.escape(@incident.t("checks.#{key}.tag"))}\z/
      assert_select ".iv-inset", 0
    end
  end

  test "a check waiting for its prediction changes nothing on the monitor" do
    %w[window safe fast].each do |step|
      get incident_path(@incident, steps: [ step ])

      assert_select ".np-chip, .iv--window, .iv-dim, .iv-cool, .iv-bands--hard", 0
      assert_select ".iv-bands"
    end
  end

  test "the monitor shows what the last take showed" do
    get incident_path(@incident, steps: %w[window window:gone])
    assert_select "svg.iv--window .iv-cool"
    assert_select ".iv-bands", 0

    get incident_path(@incident, steps: %w[safe safe:gone])
    assert_select ".iv-split"
    assert_select ".iv-bands", 0

    get incident_path(@incident, steps: %w[safe safe:gone fast fast:stronger])
    assert_select ".iv-bands--hard"
    assert_select ".iv-split", 0
  end

  test "solving cleans the picture and shows the cause" do
    get incident_path(@incident, steps: %w[safe safe:gone shutter])

    assert_select "svg.iv--solved .iv-fade"
    assert_select ".iv-speech"
    assert_select ".iv-inset text", text: @incident.t("scene.slow")
  end

  test "letting the guest go empties the chair and keeps the bands" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[release])

      assert_select ".iv-foam"
      assert_select ".iv-head-guest, .iv-fade", 0
      assert_select ".iv-bands"
      assert_select ".np-chip text", text: @incident.t("checks.release.tag", locale:)
      assert_cause_hidden(locale)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "running out of time sends the guest to the door" do
    get incident_path(@incident, steps: %w[second lens window window:gone])

    assert_select ".iv-leaving"
    assert_select ".iv-head-guest", 0
    assert_select ".iv-bands"
    assert_select ".np-chip", 3
    assert_cause_hidden(:ru)
  end

  private
    def assert_cause_hidden(locale)
      assert_select ".iv-inset", 0
      markup = css_select("svg.station__art").first.to_s
      %w[pulses slow fit solved].each { assert_not_includes markup, @incident.t("scene.#{it}", locale:) }
    end
end

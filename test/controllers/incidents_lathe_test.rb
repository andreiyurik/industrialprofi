require "test_helper"

class IncidentsLatheTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("razmer-upolzaet") }

  test "the drawing shows no reading and no cause at the start" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:)

      assert_select "svg.station__art.lt[aria-label]"
      assert_select ".lt .np-chip", 0
      assert_select ".lt-scribble", 1
      assert_select ".lt-trend, .lt-limit, .lt-dial, .lt-lens, .lt-key, .lt-probe", 0
      assert_select ".lt-drift, .lt-alarm, .lt-door, .lt-glass, .lt-spin, .lt--running", 0
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "a reading appears only after its check and its prediction" do
    { %w[chart chart:back] => "chart", %w[mic] => "mic", %w[cool cool:um3] => "cool", %w[insert] => "insert",
      %w[holder] => "holder", %w[idle idle:moved] => "idle" }.each do |steps, key|
      get incident_path(@incident, steps:)

      assert_select ".lt .np-chip text", text: @incident.t("checks.#{key}.tag")
      assert_select ".lt .np-chip", 1
      assert_select ".lt-drift, .lt-alarm", 0
    end

    %w[chart cool idle].each do |key|
      get incident_path(@incident, steps: [ key ])

      assert_select ".lt .np-chip", 0
      assert_select ".lt-trend, .lt-dial, .lt-probe", 0
    end
  end

  test "the chart draws exactly the sizes of the log" do
    reading = @incident.t("checks.chart.reading", locale: :ru)
    logged = reading.scan(/— (\d+,\d+)/).flatten.map { it.tr(",", ".").to_f }

    get incident_path(@incident, steps: %w[chart chart:back])

    assert_equal 8, logged.size
    assert_select ".lt-dot", logged.size
    assert_select ".lt-dot--over", logged.count { it > 30.000 }
  end

  test "solved warms the machine up and settles the sizes" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[chart chart:back idle idle:moved warmup])

      assert_select ".lt--running .lt-spin"
      assert_select ".lt-glass"
      assert_select ".lt-settled"
      assert_select ".lt-dot--good", 4
      assert_select "text.lt-alarm", text: @incident.t("scene.cause_second", locale:)
      assert_no_match(/translation missing/i, response.body)
    end
  end

  test "the micrometer on a turning shaft ends calmly without the cause" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[live])

      assert_select ".lt-door"
      assert_select "text.lt-alarm", text: @incident.t("scene.torn_second", locale:)
      assert_select ".lt-trend, .lt-dial", 0
      assert_no_cause(locale)
    end
  end

  test "running out of time shows only the consequence and the readings taken" do
    %i[ru en].each do |locale|
      get incident_path(@incident, locale:, steps: %w[idle idle:moved cool cool:um3 mic insert holder chart chart:back])

      assert_select ".lt-tag-text", text: @incident.t("scene.rework", locale:)
      assert_select ".lt-trend"
      assert_select "text.lt-alarm", 0
      assert_no_cause(locale)
    end
  end

  private
    def assert_no_cause(locale)
      assert_select ".lt-drift, .lt-settled, .lt-glass, .lt--running", 0
      label = css_select("svg.station__art").first["aria-label"]
      drawn = css_select("svg.station__art text").map(&:text)
      %w[cause_first cause_second warmed offset].each do |key|
        words = @incident.t("scene.#{key}", locale:)
        assert_not_includes drawn, words
        assert_not_includes label, words
      end
      assert_no_match(/translation missing/i, response.body)
    end
end

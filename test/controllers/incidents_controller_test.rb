require "test_helper"

class IncidentsControllerTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("nasos-stoit") }

  test "opens for a guest, unindexed and not publicly cacheable" do
    get incident_path(@incident)

    assert_response :success
    assert_select "meta[name=robots][content=?]", "noindex, follow"
    assert_no_match "public", response.headers["Cache-Control"]
    assert_select "turbo-frame#incident[data-turbo-action=advance]" do
      @incident.checks.each { assert_select "[popover] button[name='steps[]'][value=?]", it.key, 1 }
      assert_select "button[name='steps[]']", @incident.checks.size
    end

    get incident_path(@incident, steps: %w[inputs])
    assert_select "button[name='steps[]']", @incident.checks.size - 1 + @incident.diagnoses.size
  end

  test "keeps readings, explanations and the cause out of the page until they are earned" do
    get incident_path(@incident)
    assert_no_secrets except: []

    get incident_path(@incident, steps: %w[inputs])
    assert_no_secrets except: [ @incident.t("checks.inputs.reading") ]

    get incident_path(@incident, steps: %w[stuck_stop])
    assert_no_secrets except: [ @incident.t("diagnoses.stuck_stop.why") ]
  end

  test "the right route ends with the debrief" do
    get incident_path(@incident, steps: %w[inputs terminal button broken_wire])

    assert_select ".incident-debrief[data-outcome=solved]"
    assert_select "button[name='steps[]']", false
    assert_includes page_text, @incident.t("cause")
    assert_not_includes page_text, @incident.t("guess")
    assert_select "a[href=?]", incident_path(@incident), I18n.t("incidents.restart")
  end

  test "a wrong diagnosis explains itself and keeps the choices open" do
    get incident_path(@incident, steps: %w[terminal input_module])

    assert_includes page_text, @incident.t("diagnoses.input_module.after.terminal")
    assert_select ".incident-debrief", false
    assert_select "input[type=hidden][name='steps[]']", 2
    assert_select "button[value=input_module]", false
  end

  test "the jumper and the deadline both end the run" do
    get incident_path(@incident, steps: %w[jumper])
    assert_select ".incident-debrief[data-outcome=dangerous]"

    get incident_path(@incident, steps: %w[module lt1 coil output])
    assert_select ".incident-debrief[data-outcome=out_of_time]"
  end

  test "junk in the query never breaks the page" do
    [ "steps=inputs", "steps[a]=inputs", "steps[][a]=1", "steps[]=nope&verdict[]=x", "steps[]=" ].each do |query|
      get "#{incident_path(@incident)}?#{query}"
      assert_response :success, query
    end
  end

  test "speaks English" do
    get incident_path(@incident, locale: :en, steps: %w[inputs])

    assert_includes page_text, I18n.t("incidents.nasos-stoit.checks.inputs.reading", locale: :en)
    assert_select ".translation_missing", false
  end

  test "every callout opens and ends without missing texts in both languages" do
    Incident.all.product(%i[ru en]).each do |incident, locale|
      route = incident.expert_checks.flat_map { |check| [ check.key, ("#{check.key}:#{check.expected}" if check.predictable?) ].compact }

      [ [], incident.checks.map(&:key).first(1), route + [ incident.answer ], [ incident.answer ] ].each do |steps|
        get incident_path(incident, locale:, steps:)
        assert_response :success
        assert_no_match(/translation missing/i, response.body, "#{incident.slug} #{locale} #{steps}")
      end
    end
  end

  test "only the pump station callouts link to the station passport" do
    lessons(:pteep).update!(slug: Incident::PASSPORT_SLUG)

    get incident_path("nasos-stoit")
    assert_select ".incident__call a[href=?]", lesson_path(Incident::PASSPORT_SLUG)

    get incident_path("uzo-i-chaynik")
    assert_select ".incident__call a", false
  end

  test "the cause stays folded after a callout that went wrong" do
    get incident_path(@incident, steps: %w[jumper])
    assert_select ".incident-debrief[data-outcome=dangerous] details:not([open]) summary", I18n.t("incidents.reveal")
    assert_select ".incident-debrief details p", text: @incident.t("cause")

    get incident_path(@incident, steps: %w[inputs terminal button broken_wire])
    assert_select ".incident-debrief details", false
    assert_select ".incident-debrief > p", text: @incident.t("cause")
  end

  test "unknown incident is a 404" do
    get incident_path("nope")
    assert_response :not_found
  end

  test "the pump program lesson links to the incident" do
    lessons(:pteep).update!(slug: @incident.lesson_slug)

    get lesson_path(@incident.lesson_slug)
    assert_select "a[href=?]", incident_path(@incident)
  end

  test "watching offers one next step and shows the technician's reasoning" do
    incident = Incident.find("uroven-propal")

    get incident_path(incident)
    assert_select "button[name='steps[]']:not([value=channel])", 0
    assert_select "button.station__place[value=channel]"

    get incident_path(incident, steps: %w[channel cabinet sensor broken_cable])
    assert_select ".incident-debrief[data-outcome=watched]"
    assert_includes page_text, incident.t("expert.sensor")
    assert_select "a[href=?]", incident_path("ekran-vret")
  end

  test "a prediction is asked before the reading is shown" do
    incident = Incident.find("ekran-vret")

    get incident_path(incident, steps: %w[scale])
    assert_select "button[name='steps[]']", 3
    assert_not_includes page_text, incident.t("checks.scale.reading")

    get incident_path(incident, steps: %w[scale scale:m3])
    assert_includes page_text, incident.t("checks.scale.reading")
    assert_includes page_text, incident.t("checks.scale.predict.notes.m3")
  end

  test "a reading appears on the station only after its check, the fault only at the end" do
    incident = Incident.find("posle-dozhdya")

    get incident_path(incident, steps: %w[channel])
    assert_select ".st-value--read", text: incident.t("checks.channel.tag"), count: 1
    assert_select ".st-fault", 0

    get incident_path(incident, steps: %w[channel display disconnect])
    assert_equal [ incident.t("checks.disconnect.tag_terminals"), incident.t("checks.disconnect.tag") ], css_select(".st-value--read").map(&:text)

    get incident_path(incident, steps: %w[channel disconnect leakage])
    assert_select ".st-fault"
  end

  test "the cabinet loses the signal while the sensor is disconnected" do
    incident = Incident.find("posle-dozhdya")

    get incident_path(incident, steps: %w[disconnect])
    assert_select ".st-screen-text", text: incident.t("scene.interrupted")
    assert_select ".st-lamp--on"

    get incident_path(incident, steps: %w[disconnect box])
    assert_select ".st-screen-text", text: incident.t("scene.screen")
    assert_select ".st-lamp--on", 0
  end

  test "help explains the mechanics and the cause is asked only after a first check" do
    incident = Incident.find("ekran-vret")

    Incident.all.each do |any|
      get incident_path(any)
      assert_select "button[popovertarget=incident-help]"
      assert_select "#incident-help li", 3
      assert_no_match(/%\{/, css_select("#incident-help").text)
    end

    get incident_path(incident)
    assert_includes page_text, incident.t("goal")
    assert_select "button[popovertarget=cause]", 0

    get incident_path(incident, steps: %w[loop loop:ma147])
    assert_select "button[popovertarget=cause]"
  end

  test "every incident plays to its cause in both languages" do
    Incident.all.product(%i[ru en]).each do |incident, locale|
      route = incident.expert_checks.flat_map { [ it.key, (incident_prediction(it) if it.predictable?) ].compact }
      get incident_path(incident, locale:, steps: route + [ incident.answer ])

      assert_select ".incident-debrief[data-outcome=?]", incident.watch? ? "watched" : "solved"
      assert_no_match(/translation missing/i, response.body)
      assert_not_includes page_text, incident.t("guess") if incident.t?("guess")
    end
  end

  test "the practice tab lists the profession's callouts" do
    lessons(:pteep).update!(slug: "metrologiya-poverka-pogreshnost")

    get path_practice_path(lessons(:pteep).path)
    assert_select ".incident-card", 3
  end

  private
    def incident_prediction(check) = "#{check.key}:#{check.expected}"

    def page_text = Nokogiri::HTML(response.body).text

    def assert_no_secrets(except:)
      secrets = @incident.checks.map { @incident.t("checks.#{it.key}.reading") } +
        @incident.diagnoses.reject { it.key == @incident.answer }.map { @incident.t("diagnoses.#{it.key}.why") } +
        [ @incident.t("cause"), @incident.t("silence"), @incident.t("guess") ]
      body = CGI.unescapeHTML(response.body)

      (secrets - except - [ "0 В." ]).each { assert_not_includes body, it }
      assert_select ".incident-debrief", false
    end
end

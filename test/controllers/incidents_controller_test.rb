require "test_helper"

class IncidentsControllerTest < ActionDispatch::IntegrationTest
  setup { @incident = Incident.find("nasos-stoit") }

  test "opens for a guest, unindexed and not publicly cacheable" do
    get incident_path(@incident)

    assert_response :success
    assert_select "meta[name=robots][content=?]", "noindex, follow"
    assert_no_match "public", response.headers["Cache-Control"]
    assert_select "turbo-frame#incident[data-turbo-action=advance] button[name='steps[]']",
      @incident.checks.size + @incident.diagnoses.size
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

  test "unknown incident is a 404" do
    get incident_path("nope")
    assert_response :not_found
  end

  test "the pump program lesson links to the incident" do
    lessons(:pteep).update!(slug: @incident.lesson_slug)

    get lesson_path(@incident.lesson_slug)
    assert_select "a[href=?]", incident_path(@incident)
  end

  private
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

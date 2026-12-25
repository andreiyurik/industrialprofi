require "application_system_test_case"

class IncidentsTest < ApplicationSystemTestCase
  test "a learner investigates, guesses wrong, goes back and finds the cause" do
    incident = Incident.find("nasos-stoit")
    visit incident_path(incident)

    click_button I18n.t("incidents.places.controller")
    click_button incident.t("checks.inputs.label")
    assert_text incident.t("checks.inputs.reading")
    assert_selector ".incident-entry:focus"
    assert_match "steps", current_url

    click_button I18n.t("incidents.name_cause")
    click_button incident.t("diagnoses.dry_run.label")
    assert_text incident.t("diagnoses.dry_run.why")

    page.go_back
    assert_no_text incident.t("diagnoses.dry_run.why")
    assert_text incident.t("checks.inputs.reading")

    click_button I18n.t("incidents.places.strip")
    click_button incident.t("checks.terminal.label")
    click_button I18n.t("incidents.places.button")
    click_button incident.t("checks.button.label")
    click_button I18n.t("incidents.name_cause")
    click_button incident.t("diagnoses.broken_wire.label")

    assert_selector ".incident-debrief__title:focus", text: I18n.t("incidents.outcomes.solved.title")
    assert_selector "[aria-live]", text: I18n.t("incidents.outcomes.solved.title"), visible: :all

    click_link I18n.t("incidents.restart")
    assert_text incident.t("goal")
    assert_no_selector ".incident-debrief, .incident-past"
  end

  test "a learner plays on the station diagram" do
    incident = Incident.find("ekran-vret")
    visit incident_path(incident)

    click_button I18n.t("incidents.places.controller")
    click_button incident.t("checks.scale.label")
    assert_no_text incident.t("checks.scale.reading")

    click_button incident.t("checks.scale.predict.options.m2")
    assert_text incident.t("checks.scale.reading")

    click_button I18n.t("incidents.name_cause")
    click_button incident.t("diagnoses.scale_range.label")
    assert_selector ".incident-debrief[data-outcome=solved]"
    assert_no_selector "button.station__place"
  end
end

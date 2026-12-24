require "application_system_test_case"

class IncidentsTest < ApplicationSystemTestCase
  test "a learner investigates, guesses wrong, goes back and finds the cause" do
    incident = Incident.find("nasos-stoit")
    visit incident_path(incident)

    click_button incident.t("checks.inputs.label")
    assert_text incident.t("checks.inputs.reading")
    assert_selector ".incident-entry:focus"
    assert_match "steps", current_url

    click_button incident.t("diagnoses.dry_run.label")
    assert_text incident.t("diagnoses.dry_run.why")

    page.go_back
    assert_no_text incident.t("diagnoses.dry_run.why")
    assert_text incident.t("checks.inputs.reading")

    click_button incident.t("checks.terminal.label")
    click_button incident.t("checks.button.label")
    click_button incident.t("diagnoses.broken_wire.label")

    assert_selector ".incident-debrief__title:focus", text: I18n.t("incidents.outcomes.solved.title")
    assert_selector "[aria-live]", text: I18n.t("incidents.outcomes.solved.title"), visible: :all

    click_link I18n.t("incidents.restart")
    assert_no_selector ".incident-entry"
  end
end

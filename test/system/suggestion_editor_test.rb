require "application_system_test_case"

class SuggestionEditorTest < ApplicationSystemTestCase
  test "a reader's edit keeps the article's diagrams and is confirmed on the article" do
    lesson = lessons(:pteep)
    lesson.update!(body: "Текст статьи.\n\n![Схема петли](diagram:current-loop)")
    sign_in_as users(:member)
    visit new_lesson_suggestion_path(lesson, section: "body")

    assert_selector "lexxy-editor figure"
    assert_includes evaluate_script("getComputedStyle(document.querySelector('lexxy-editor .attachment__container'), '::before').content"),
      I18n.t("suggestions.diagram_note")
    assert_no_selector "lexxy-toolbar button[name='image']"

    # The button moves down while the editor loads, so on a slow machine a mouse click lands beside it.
    find_button(I18n.t("suggestions.submit")).execute_script("this.click()")

    # The article is rendered here for the first time, which alone can outlast the default wait.
    assert_text I18n.t("flash.suggestion_submitted"), wait: 20
    assert_equal 0, LessonSuggestion.order(:id).last.lost_figures
  end

  test "a wrong password is explained and the email stays" do
    visit new_session_path
    fill_in "email_address", with: users(:member).email_address
    fill_in "password", with: "wrong-password"
    find(".auth__submit").click

    assert_text I18n.t("auth.invalid_credentials")
    assert_field "email_address", with: users(:member).email_address
  end
end

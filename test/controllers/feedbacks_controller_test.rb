require "test_helper"

class FeedbacksControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "requires authentication" do
    get new_feedback_url
    assert_redirected_to new_session_url
  end

  test "signed-in user sends a message and the founder is notified" do
    sign_in_as users(:member)

    assert_enqueued_emails 1 do
      assert_difference "Feedback.count", 1 do
        post feedbacks_url, params: { feedback: { body: "Отличный проект, добавьте КИПиА!", page_url: "http://localhost/paths/elektrik" } }
      end
    end

    assert_redirected_to dashboard_url
    feedback = Feedback.newest_first.first
    assert_equal users(:member), feedback.user
    assert_nil feedback.read_at
  end

  test "the form offers Telegram as the direct line" do
    sign_in_as users(:member)
    get new_feedback_url
    assert_select "a[href=?][target=_blank]", Rails.application.config.x.site.telegram_url, text: /Telegram/
    assert_select ".feedback__promise .icon--paper-plane-tilt"
  end

  test "a mistake reported from an article returns to that article" do
    sign_in_as users(:member)
    article = lesson_path(lessons(:pteep))

    get new_feedback_url(about: "error", from: article)
    assert_match I18n.t("feedbacks.error_title"), response.body

    post feedbacks_url, params: { feedback: { body: "Опечатка", page_url: article } }
    assert_redirected_to article
  end

  test "a foreign page address never becomes the redirect target" do
    sign_in_as users(:member)
    post feedbacks_url, params: { feedback: { body: "Привет", page_url: "//evil.example/ru/lessons/x" } }
    assert_redirected_to dashboard_url
  end

  test "rejects an empty message" do
    sign_in_as users(:member)

    assert_no_difference "Feedback.count" do
      post feedbacks_url, params: { feedback: { body: "" } }
    end
    assert_response :unprocessable_entity
  end

  test "the profession-idea entry tailors the form and seeds a distinguishing marker" do
    sign_in_as users(:member)
    get new_feedback_url(about: "profession")
    assert_response :success
    assert_match I18n.t("feedbacks.profession_title"), response.body
    assert_match I18n.t("feedbacks.profession_prefill"), response.body
  end
end

require "test_helper"

class LessonSuggestionsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:member) }

  test "new returns success" do
    get new_lesson_suggestion_path(lesson_slug: lessons(:pteep).slug)
    assert_response :success
    assert_match lessons(:pteep).title, response.body
  end

  test "new lets the author switch between the sections the lesson has" do
    lesson = lessons(:pteep)
    lesson.update!(description: "Коротко", body: "Текст", task: "")
    get new_lesson_suggestion_path(lesson)

    assert_select ".suggestion-sections a", 2
    assert_select ".suggestion-sections a[aria-current]", I18n.t("suggestions.section_body")
    assert_select ".suggestion-sections a[href*='section=description']"
  end

  test "new hands a Markdown placeholder to the editor as an attachment, not the reader's pending box" do
    lesson = lessons(:pteep)
    lesson.update!(body: "![Схема](TODO-shema.png)")

    get new_lesson_suggestion_path(lesson_slug: lesson.slug)
    assert_response :success
    assert_includes response.body, "action-text-attachment"
    assert_not_includes response.body, I18n.t("lessons.image_pending")
  end

  test "signed-out visitors are sent to sign in" do
    sign_out
    get new_lesson_suggestion_path(lesson_slug: lessons(:pteep).slug)
    assert_redirected_to new_session_path
  end

  test "create with valid data redirects with notice" do
    assert_difference "LessonSuggestion.count", 1 do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: {
          section: "body",
          body_markdown: "Improved content here"
        }
      }
    end
    assert_redirected_to lesson_path(lessons(:pteep))
    assert_equal I18n.t("flash.suggestion_submitted"), flash[:notice]
  end

  test "create signs the suggestion with the current user's name" do
    post lesson_suggestions_path(lessons(:pteep)), params: {
      lesson_suggestion: { section: "body", body_markdown: "Improved content here" }
    }
    assert_equal users(:member).name, LessonSuggestion.order(:created_at, :id).last.author_name
  end

  test "a full pending backlog blocks new suggestions with an alert" do
    cap = LessonSuggestionsController::MAX_PENDING_PER_USER
    cap.times do
      users(:member).lesson_suggestions.create!(
        lesson: lessons(:pteep), author_name: users(:member).name,
        section: "body", body_markdown: "pending", status: "pending"
      )
    end

    assert_no_difference "LessonSuggestion.count" do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: { section: "body", body_markdown: "one more" }
      }
    end
    assert_response :too_many_requests
    assert_includes response.body, I18n.t("flash.too_many_pending")
  end

  test "decided suggestions do not count toward the pending cap" do
    cap = LessonSuggestionsController::MAX_PENDING_PER_USER
    cap.times do
      users(:member).lesson_suggestions.create!(
        lesson: lessons(:pteep), author_name: users(:member).name,
        section: "body", body_markdown: "old", status: "approved"
      )
    end

    assert_difference "LessonSuggestion.count", 1 do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: { section: "body", body_markdown: "still allowed" }
      }
    end
  end

  test "trusted editors are exempt from the pending cap" do
    sign_in_as users(:editor)
    cap = LessonSuggestionsController::MAX_PENDING_PER_USER
    cap.times do
      users(:editor).lesson_suggestions.create!(
        lesson: lessons(:pteep), author_name: users(:editor).name,
        section: "body", body_markdown: "pending", status: "pending"
      )
    end

    assert_difference "LessonSuggestion.count", 1 do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: { section: "body", body_markdown: "editor edit" }
      }
    end
  end

  test "signed-out visitors cannot create" do
    sign_out
    assert_no_difference "LessonSuggestion.count" do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: { section: "body", body_markdown: "Improved content here" }
      }
    end
    assert_redirected_to new_session_path
  end

  test "create captures the edit reason and a base snapshot" do
    post lesson_suggestions_path(lessons(:pteep)), params: {
      lesson_suggestion: {
        section: "body",
        body_markdown: "Improved content here",
        edit_reason: "Поправил опечатку"
      }
    }
    suggestion = LessonSuggestion.order(:created_at, :id).last
    assert_equal "Поправил опечатку", suggestion.edit_reason
    assert_includes suggestion.base_content, "Содержание урока по ПТЭЭП"
  end

  test "an article edited while the reader was writing makes the suggestion stale" do
    lesson = lessons(:pteep)
    get new_lesson_suggestion_path(lesson_slug: lesson.slug)
    opened = css_select("input[name=opened_digest]").first["value"]
    lesson.revise!(section: "body", html: "<p>Новый абзац редактора</p>", editor_name: "A", edit_reason: nil, source: "admin")

    post lesson_suggestions_path(lesson), params: {
      opened_digest: opened, lesson_suggestion: { section: "body", body_markdown: "Правка по старому тексту" }
    }
    assert_predicate LessonSuggestion.order(:id).last, :stale?

    get new_lesson_suggestion_path(lesson_slug: lesson.slug)
    post lesson_suggestions_path(lesson), params: {
      opened_digest: css_select("input[name=opened_digest]").first["value"],
      lesson_suggestion: { section: "body", body_markdown: "Правка по новому тексту" }
    }
    assert_not_predicate LessonSuggestion.order(:id).last, :stale?
  end

  test "create without body_markdown re-renders form" do
    assert_no_difference "LessonSuggestion.count" do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        lesson_suggestion: {
          body_markdown: ""
        }
      }
    end
    assert_response :unprocessable_entity
  end

  # No honeypot on this form: authors are signed in and rate-limited, and a
  # honeypot tripped by browser autofill silently destroyed real work.
  test "create ignores a stray company param instead of dropping the edit" do
    assert_difference "LessonSuggestion.count", 1 do
      post lesson_suggestions_path(lessons(:pteep)), params: {
        company: "autofilled by a password manager",
        lesson_suggestion: {
          section: "body",
          body_markdown: "Honest edit"
        }
      }
    end
    assert_redirected_to lesson_path(lessons(:pteep))
  end
end

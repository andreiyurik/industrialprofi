require "test_helper"

class LessonsControllerTest < ActionDispatch::IntegrationTest
  test "show returns success for published lesson" do
    get lesson_path(lessons(:pteep))
    assert_response :success
    assert_match lessons(:pteep).title, response.body
  end

  test "a lesson of an unlisted profession stays public and points to the listed ones" do
    get lesson_path(lessons(:svarka_intro))
    assert_select ".callout a[href=?]", path_path(paths(:electrician)), count: 0

    paths(:welder).update!(listed: false)
    get lesson_path(lessons(:svarka_intro))
    assert_response :success
    assert_select ".callout a[href=?]", path_path(paths(:electrician))
  end

  test "the lesson bar leads back, to tracking and forward, the last lesson to the profession" do
    get lesson_path(lessons(:gruppy_dopuska))
    assert_select "a.lesson-complete__previous[href=?]", lesson_path(lessons(:pteep))
    assert_select "a.lesson-complete__toggle[href*='signup']", I18n.t("lessons.track_progress")
    assert_select "a.lesson-complete__next[href=?]", lesson_path(lessons(:zazemlenie))

    get lesson_path(lessons(:pteep))
    assert_select "a.lesson-complete__previous", false

    get lesson_path(lessons(:pteep).path.lessons.ordered.last)
    assert_select "a.lesson-complete__next[href=?]", path_path(paths(:electrician))
  end

  test "show returns 404 for unknown slug" do
    get lesson_path(slug: "nonexistent")
    assert_response :not_found
  end

  test "a lesson of a curated profession carries the quiet byline and reviewedBy JSON-LD" do
    users(:editor).update!(headline: "Инженер-электрик, 12 лет")

    get lesson_path(lessons(:pteep))
    assert_select ".lesson-attribution", text: /Инженер-электрик, 12 лет/
    assert_match "reviewedBy", response.body
    assert_match "dateModified", response.body
  end

  test "a lesson without curators or contributors renders no byline" do
    get lesson_path(lessons(:svarka_intro)) # the welder has no curator (see editorships fixture)
    assert_select ".lesson-attribution", false
    assert_no_match(/reviewedBy/, response.body)
  end

  # ── Conditional GET (crawl efficiency / server load) ──

  test "an anonymous re-request of an unchanged lesson gets a 304" do
    get lesson_path(lessons(:pteep))
    assert_response :success
    last_modified = response.headers["Last-Modified"]
    assert last_modified.present?, "expected a Last-Modified header for anonymous requests"

    get lesson_path(lessons(:pteep)), headers: { "If-Modified-Since" => last_modified }
    assert_response :not_modified
  end

  test "an anonymous re-request with a stale etag gets the changed lesson" do
    get lesson_path(lessons(:pteep))
    etag = response.headers["ETag"]

    travel 2.seconds do
      lessons(:pteep).update!(title: "Новый заголовок урока")
      get lesson_path(lessons(:pteep)), headers: { "If-None-Match" => etag }
    end
    assert_response :success
    assert_includes response.body, "Новый заголовок урока"
  end

  test "signed-in users always render fresh (no conditional 304)" do
    get lesson_path(lessons(:pteep))
    anon_last_modified = response.headers["Last-Modified"]

    sign_in_as users(:member)
    get lesson_path(lessons(:pteep)), headers: { "If-Modified-Since" => anon_last_modified }
    assert_response :success
  end

  # ── Draft visibility / editor preview ──

  test "a lesson in an unpublished profession is 404 for the public" do
    get lesson_path(lessons(:draft_lesson))
    assert_response :not_found
  end

  test "a member cannot preview an unpublished lesson" do
    sign_in_as users(:member)
    get lesson_path(lessons(:draft_lesson))
    assert_response :not_found
  end

  test "an admin can preview an unpublished lesson, with a draft banner" do
    sign_in_as users(:admin)
    get lesson_path(lessons(:draft_lesson))
    assert_response :success
    assert_match lessons(:draft_lesson).title, response.body
    assert_match I18n.t("lessons.preview_banner"), response.body
  end

  test "show displays resources" do
    get lesson_path(lessons(:pteep))
    assert_match resources(:pteep_doc).title, response.body
  end

  test "show displays the resource note under its link" do
    get lesson_path(lessons(:zazemlenie))
    assert_select ".lesson-resource__note", text: resources(:zazemlenie_gost).note
  end

  test "sidebar shows the current course's contents" do
    get lesson_path(lessons(:gruppy_dopuska))
    assert_match courses(:el_basics).title, response.body  # sidebar header = course
    assert_match lessons(:pteep).title, response.body      # sibling lesson in same course
  end

  test "next link flows across course boundaries within the profession" do
    # gruppy_dopuska is the last lesson of el_basics; next is the first of el_pue.
    get lesson_path(lessons(:gruppy_dopuska))
    assert_match lesson_path(lessons(:zazemlenie)), response.body
  end

  test "show markdown format returns raw markdown" do
    get lesson_path(lessons(:pteep), format: :md)
    assert_response :success
    assert_match %r{text/markdown}, response.content_type
    assert_includes response.body, lessons(:pteep).title
    assert_includes response.body, lessons(:pteep).body
  end

  test "show renders markdown in html body" do
    get lesson_path(lessons(:pteep))
    assert_select "div.prose"
  end

  test "the lesson toc is one flat list, with an introduction only when text precedes the first heading" do
    get lesson_path(lessons(:pteep))
    assert_select ".lesson-toc__link[href='#study']", I18n.t("lessons.introduction")

    lessons(:pteep).update!(body: "## Порядок допуска\n\nТекст")
    get lesson_path(lessons(:pteep))
    assert_select ".lesson-toc__link[href='#study']", false

    lessons(:pteep).update!(body: "Текст без заголовков")
    get lesson_path(lessons(:pteep))
    assert_select ".lesson-toc__link[href='#study']", I18n.t("lessons.study_section")
  end

  test "show renders the lesson toc with anchored body headings" do
    get lesson_path(lessons(:pteep))
    assert_select "aside.lesson-toc" do
      assert_select ".lesson-toc__link[href='#study']"
      # anchors are transliterated to ASCII (Turbo can't scroll to Cyrillic fragments)
      assert_select ".lesson-toc__link[href='#poryadok-dopuska-k-rabotam']", text: "Порядок допуска к работам"
    end
    # the in-body heading itself carries the matching anchor
    assert_select "h2#poryadok-dopuska-k-rabotam"
  end

  test "practice lesson shows the journal CTA under the task for signed-in users" do
    get lesson_path(lessons(:praktika_shchitok))
    assert_select ".lesson-task-journal", false # signed out — no dead CTA

    sign_in_as users(:member)
    get lesson_path(lessons(:praktika_shchitok))
    assert_select ".lesson-task-journal"

    get lesson_path(lessons(:pteep)) # theory lesson — task, but no journal CTA
    assert_select ".lesson-task-journal", false
  end

  test "the completion bar carries no journal link — journaling lives with the task" do
    sign_in_as users(:member)
    get lesson_path(lessons(:praktika_shchitok)) # even on practice
    assert_select ".lesson-complete__journal", false
    assert_select ".lesson-task-journal" # the one journal CTA, in the task section
  end

  test "edit-lesson button only shows to a user who can edit this profession" do
    # signed out: no button
    get lesson_path(lessons(:pteep))
    assert_select "a.lesson__edit", false

    # a plain member: no button
    sign_in_as users(:member)
    get lesson_path(lessons(:pteep))
    assert_select "a.lesson__edit", false
    sign_out

    # an editor sees it on a profession they were granted, linking to the editor
    sign_in_as users(:editor)
    get lesson_path(lessons(:pteep)) # electrician — granted
    assert_select "a.lesson__edit[href=?]", edit_admin_lesson_path(lessons(:pteep))
    # and the "edit links" button by the resources block jumps to the link editor
    assert_select "a.resource-block__edit[href=?]",
      edit_admin_lesson_path(lessons(:pteep), anchor: "resources-editor")
    # but NOT on a profession they were not granted (welder)
    get lesson_path(lessons(:svarka_intro))
    assert_select "a.lesson__edit", false
    sign_out

    # an admin sees it everywhere
    sign_in_as users(:admin)
    get lesson_path(lessons(:svarka_intro))
    assert_select "a.lesson__edit[href=?]", edit_admin_lesson_path(lessons(:svarka_intro))
  end

  test "lesson history tool: always in the top utility bar for everyone — never names on the page" do
    # Guests (and crawlers) reach the provenance too — the tool doesn't wait
    # for a community edit; the history page handles the empty case.
    get lesson_path(lessons(:pteep))
    assert_select ".lesson__topbar a[href=?]", lesson_revisions_path(lessons(:pteep))

    # Contributor names stay off the article — credit lives behind the tool.
    lessons(:pteep).revise!(section: "body", html: "<p>ещё точнее</p>",
                            editor_name: "Наталья Орлова", edit_reason: "уточнила", source: "suggestion")
    get lesson_path(lessons(:pteep))
    assert_select ".lesson__topbar a[href=?]", lesson_revisions_path(lessons(:pteep))
    assert_no_match(/Наталья Орлова/, response.body)
  end

  test "a practice lesson shows the signed-in learner their own journal entries for it" do
    lesson = lessons(:praktika_shchitok)
    users(:member).journal_entries.create!(lesson: lesson, title: "Собрал щиток", body: "Получилось")

    sign_in_as users(:member)
    get lesson_path(lesson)
    assert_match I18n.t("lessons.journal_entries_title"), response.body
    assert_match "Собрал щиток", response.body

    # A guest sees neither the entries nor the block.
    sign_out
    get lesson_path(lesson)
    assert_no_match(/Собрал щиток/, response.body)
  end

  test "reading mode cookie renders the stripped layout server-side" do
    get lesson_path(lessons(:pteep))
    assert_select "div.lesson-layout--reading", false

    cookies[:reading_mode] = "1"
    get lesson_path(lessons(:pteep))
    assert_select "div.lesson-layout--reading"
  end

  test "collapsed sidebar cookie renders the layout server-side and busts a guest's cached page" do
    get lesson_path(lessons(:pteep))
    assert_select "div.lesson-layout--sidebar-collapsed", false
    validators = { "If-None-Match" => response.headers["ETag"], "If-Modified-Since" => response.headers["Last-Modified"] }

    get lesson_path(lessons(:pteep)), headers: validators
    assert_response :not_modified

    cookies[:lesson_sidebar] = "collapsed"
    get lesson_path(lessons(:pteep)), headers: validators
    assert_response :success
    assert_select "div.lesson-layout--sidebar-collapsed"
  end

  test "show renders both required and optional resource groups" do
    get lesson_path(lessons(:pteep))
    assert_response :success
    assert_match I18n.t("lessons.required_group"), response.body
    assert_match I18n.t("lessons.optional_group"), response.body
    assert_match resources(:pteep_doc).title, response.body
    assert_match resources(:pteep_article).title, response.body
  end

  test "a url-less resource is readable but rendered as a non-link" do
    lessons(:pteep).resources.create!(title: "ГОСТ без ссылки", url: nil,
      kind: "norm", origin: "seed", required: false, position: 9)

    get lesson_path(lessons(:pteep))
    assert_response :success
    assert_match "ГОСТ без ссылки", response.body                # name is shown
    assert_match "lesson-resource__link--pending", response.body # as a non-link
  end

  test "the propose-source CTA tells a guest to sign in first" do
    get lesson_path(lessons(:pteep))
    assert_match I18n.t("resource_suggestions.cta_guest"), response.body
  end

  test "a signed-in reader sees the plain propose-source CTA" do
    sign_in_as users(:member)
    get lesson_path(lessons(:pteep))
    assert_match I18n.t("resource_suggestions.cta"), response.body
    assert_no_match(/#{I18n.t("resource_suggestions.cta_guest")}/, response.body)
  end
test "a lesson offers the calculators that name it" do
  calculator = Calculator.all.find { it.lesson_slug.present? }
  lesson = lessons(:pteep)
  lesson.update!(slug: calculator.lesson_slug)

  get lesson_path(lesson)

  assert_response :success
  assert_select ".lesson-calculator[href=?]", calculator_path(calculator)
  assert_select ".lesson-calculator__title", calculator.title
end

test "a lesson no calculator names renders no calculator block" do
  lesson = lessons(:pteep)
  assert_empty Calculator.for_lesson(lesson.slug)

  get lesson_path(lesson)

  assert_select ".lesson-calculators", false
end

  test "two curators are joined with «и», never Rails' English «and»" do
    Editorship.create!(user: users(:admin), path: paths(:electrician))
    get lesson_path(lessons(:pteep))
    assert_select ".lesson-attribution", text: /Админ и Эксперт|Эксперт и Админ/
    assert_no_match " and ", response.body.scan(/lesson-attribution.*?<\/p>/m).join
  end

  test "the lesson carries Article markup anchored to its article element" do
    get lesson_path(lessons(:pteep))

    article = css_select("script[type='application/ld+json']").map { |tag| JSON.parse(tag.text) }.find { |data| data["@type"] == "Article" }
    assert article
    assert_select "article##{article["@id"].split("#").last}"
  end

  test "the description stays in the meta tag and shows on the page only without a body" do
    lesson = lessons(:pteep)
    lesson.update!(description: "Коротко о главном", body: "Текст урока")
    get lesson_path(lesson)
    assert_select "meta[name=description][content=?]", "Коротко о главном"
    assert_select ".lesson__intro", false

    lesson.update!(body: "")
    get lesson_path(lesson)
    assert_select ".lesson__intro", /Коротко о главном/
  end

  test "feedback links sit once at the end of the lesson" do
    get lesson_path(lessons(:pteep))

    assert_select ".lesson-feedback", 1 do
      assert_select "a[href=?]", new_lesson_suggestion_path(lessons(:pteep))
      assert_select "a[href*='about=error']"
      assert_select "a[href=?]", Rails.application.config.x.site.telegram_url
      assert_select "a[href=?]", lesson_revisions_path(lessons(:pteep))
    end
  end
end

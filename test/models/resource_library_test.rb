require "test_helper"

class ResourceLibraryTest < ActiveSupport::TestCase
  test "dedupes by URL, counts referencing lessons, required wins if any" do
    course = courses(:el_basics) # published course in the published electrician path
    url = "https://example.com/shared-standard"
    a = course.lessons.create!(title: "Lib Lesson A", slug: "lib-lesson-a", stage: "S", kind: "lesson")
    b = course.lessons.create!(title: "Lib Lesson B", slug: "lib-lesson-b", stage: "S", kind: "lesson")
    a.resources.create!(title: "ГОСТ Общий", url:, kind: "document", required: false)
    b.resources.create!(title: "ГОСТ Общий", url:, kind: "document", required: true)

    entry = ResourceLibrary.for(path: paths(:electrician)).find { |e| e.url == url }
    assert_not_nil entry
    assert_equal 2, entry.lesson_count, "one entry per URL, counting both lessons"
    assert entry.required?, "required if ANY referencing resource is required"
  end

  test "merges same-title entries under different URLs and strips authoring notes" do
    course = courses(:el_basics)
    a = course.lessons.create!(title: "Merge A", slug: "merge-a", stage: "S", kind: "lesson")
    b = course.lessons.create!(title: "Merge B", slug: "merge-b", stage: "S", kind: "lesson")
    a.resources.create!(title: "ГОСТ 12345 Тест", url: "https://example.com/a", kind: "document", required: true)
    b.resources.create!(title: "ГОСТ 12345 Тест (для аудита)", url: "https://example.com/b", kind: "document", required: false)

    matches = ResourceLibrary.for(path: paths(:electrician)).select { |e| e.title.include?("ГОСТ 12345 Тест") }
    assert_equal 1, matches.size, "same title under different URLs collapses to one entry"
    assert_equal "ГОСТ 12345 Тест", matches.first.title, "the authoring note is stripped from display"
    assert matches.first.required?, "required if any merged source is required"
  end

  test "one standard cited by different chapters is one entry named after the whole document" do
    course = courses(:el_basics)
    [ "СП 99.13330.2016 «Системы зданий», раздел «Отопление»", "СП 99.13330.2016 «Системы зданий», пп. 7.2.1–7.2.2 (испытания)",
      "СП 99.13330.2016 «Системы зданий»", "СП 99.13330.2020 «Системы зданий»" ].each_with_index do |title, index|
      course.lessons.create!(title: "Норма #{index}", slug: "norma-#{index}", stage: "S", kind: "lesson")
            .resources.create!(title:, kind: "norm")
    end

    entries = ResourceLibrary.for(path: paths(:electrician)).select { |e| e.title.start_with?("СП 99") }
    assert_equal [ [ "СП 99.13330.2016 «Системы зданий»", 3 ], [ "СП 99.13330.2020 «Системы зданий»", 1 ] ], entries.map { [ it.title, it.lesson_count ] }.sort
  end

  test "orders of one number and different dates stay apart, an undated one is not guessed" do
    titles = [ "Приказ Минтруда № 977н от 17.12.2020 — Правила эксплуатации тепловых установок",
               "Приказ Минтруда № 977н от 16.11.2020 — Правила работы в замкнутых пространствах",
               "Приказ Минтруда № 977н — Правила", "Приказ Минтруда № 978н от 15.12.2020 — Правила эксплуатации электроустановок",
               "Приказ Минтруда № 978н, раздел 2" ]
    titles.each_with_index do |title, index|
      courses(:el_basics).lessons.create!(title: "Приказ #{index}", slug: "prikaz-#{index}", stage: "S", kind: "lesson")
                         .resources.create!(title:, kind: "norm", url: ("https://example.org/978" if index == 4))
    end

    orders = ResourceLibrary.for(path: paths(:electrician)).select { it.title.match?(/97[78]н/) }
    assert_equal titles.first(4).sort, orders.map(&:title).sort
    assert_equal "https://example.org/978", orders.find { it.title.include?("978н") }.url
  end

  test "parts of a standard stay apart, a title without the part joins the only one" do
    [ "ГОСТ Р ИСО 555-1-2012 Сварка. Часть 1. Плавлением", "ГОСТ Р ИСО 555-1-2012 — классификация дефектов сварки",
      "ГОСТ 666-90 Трубы. Часть 1", "ГОСТ 666-90 Трубы. Часть 2" ].each_with_index do |title, index|
      courses(:el_basics).lessons.create!(title: "Часть #{index}", slug: "chast-#{index}", stage: "S", kind: "lesson")
                         .resources.create!(title:, kind: "norm")
    end

    counts = ResourceLibrary.for(path: paths(:electrician)).select { it.title.match?(/555-1|666-90/) }.map(&:lesson_count)
    assert_equal [ 1, 1, 2 ], counts.sort
  end

  test "a title naming two standards is not folded into either" do
    lesson = courses(:el_basics).lessons.create!(title: "Два", slug: "dva", stage: "S", kind: "lesson")
    lesson.resources.create!(title: "ГОСТ 777-80 Швы", kind: "norm")
    lesson.resources.create!(title: "ГОСТ 777-80 и ГОСТ 888-76: сравнение", kind: "article")

    assert_equal 2, ResourceLibrary.for(path: paths(:electrician)).count { |e| e.title.include?("777-80") }
  end

  test "carries the referencing lessons (deduped, for linking back)" do
    course = courses(:el_basics)
    url = "https://example.com/back-link"
    a = course.lessons.create!(title: "Back A", slug: "back-a", stage: "S", kind: "lesson")
    b = course.lessons.create!(title: "Back B", slug: "back-b", stage: "S", kind: "lesson")
    # Same lesson referencing the URL twice must not double-count it.
    a.resources.create!(title: "Общий док", url:, kind: "document")
    a.resources.create!(title: "Общий док", url:, kind: "document")
    b.resources.create!(title: "Общий док", url:, kind: "document")

    entry = ResourceLibrary.for(path: paths(:electrician)).find { |e| e.url == url }
    assert_equal %w[back-a back-b], entry.lessons.map(&:slug).sort, "one ref per distinct lesson"
    assert_equal entry.lessons.size, entry.lesson_count
    assert_includes entry.lessons.map(&:title), "Back A", "the lesson title comes along for the link label"
  end

  test "excludes resources from unpublished content" do
    draft_lesson = courses(:draft_course).lessons.create!(
      title: "Draft Lib Lesson", slug: "draft-lib-lesson", stage: "S", kind: "lesson"
    )
    draft_lesson.resources.create!(title: "Невидимый ГОСТ", url: "https://example.com/hidden", kind: "document")

    assert_not_includes ResourceLibrary.for.map(&:url), "https://example.com/hidden"
  end

  test "version stamps the live set and changes when it grows" do
    before = ResourceLibrary.version
    courses(:el_basics).lessons.first.resources.create!(
      title: "Свежий ГОСТ", url: "https://example.com/fresh", kind: "document"
    )
    assert_not_equal before, ResourceLibrary.version,
      "adding a live resource must bust the shared hub stamp"
  end

  test "a shared version yields the same entries as a per-path key" do
    path = paths(:electrician)
    assert_equal ResourceLibrary.for(path:).map(&:url),
                 ResourceLibrary.for(path:, version: ResourceLibrary.version).map(&:url),
      "the version only changes the cache key, never the built entries"
  end

  test "ranks required resources ahead of optional ones" do
    course = courses(:el_basics)
    lesson = course.lessons.create!(title: "Rank Lesson", slug: "rank-lesson", stage: "S", kind: "lesson")
    lesson.resources.create!(title: "Необязательная книга", url: "https://example.com/opt", kind: "article", required: false)
    lesson.resources.create!(title: "Обязательный стандарт", url: "https://example.com/req", kind: "document", required: true)

    entries = ResourceLibrary.for(path: paths(:electrician))
    req_index = entries.index { |e| e.url == "https://example.com/req" }
    opt_index = entries.index { |e| e.url == "https://example.com/opt" }
    assert req_index < opt_index, "required entries sort before optional ones"
  end
end

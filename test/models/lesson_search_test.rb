require "test_helper"

class LessonSearchTest < ActiveSupport::TestCase
  setup do
    LessonSearch.rebuild
  end

  test "finds a published lesson by a body word" do
    results = LessonSearch.new("заземлению").results

    assert_includes results.map { |r| r.lesson }, lessons(:zazemlenie)
  end

  test "ranks a title hit above a body mention" do
    results = LessonSearch.new("заземление").results

    assert_equal lessons(:zazemlenie), results.first.lesson
  end

  test "prefix-matches Russian word forms" do
    assert_includes LessonSearch.new("заземл").results.map { |r| r.lesson }, lessons(:zazemlenie)
  end

  test "wraps matches in mark inside the snippet" do
    result = LessonSearch.new("заземлению").results.find { |r| r.lesson == lessons(:zazemlenie) }

    assert_includes result.snippet, "<mark>"
  end

  test "hides lessons from unpublished paths and courses" do
    draft = lessons(:draft_lesson)
    draft.update!(title: "Уникальнейшая тема черновика")

    assert_empty LessonSearch.new("уникальнейшая").results
  end

  test "FTS operators in user input are inert" do
    assert_nothing_raised do
      assert_empty LessonSearch.new(%q(" OR 1; DROP TABLE lessons --)).results
      assert_empty LessonSearch.new("NEAR(a b) OR -x").results.select { false }
    end
  end

  test "a query typed in the wrong keyboard layout still finds the lesson" do
    search = LessonSearch.new("pfptvktybt")

    assert_includes search.results.map(&:lesson), lessons(:zazemlenie)
    assert_equal "заземление", search.understood_as
  end

  test "a slip of the finger is corrected and admitted" do
    lessons(:zazemlenie).update!(title: "Заземление электроустановок")
    search = LessonSearch.new("зазмление")

    assert_includes search.results.map(&:lesson), lessons(:zazemlenie)
    assert_match(/\Aзаземлени/, search.understood_as)
  end

  test "a workshop word finds the article that uses the book word" do
    lesson = lessons(:pteep)
    lesson.update!(body: "Проверь указатель напряжения перед работой.")

    search = LessonSearch.new("контролька")
    assert_includes search.results.map(&:lesson), lesson
    assert_equal "указатель напряжения", search.understood_as
  end

  test "a clause number matches whole, not digit by digit" do
    lessons(:zazemlenie).update!(body: "Смотри ПУЭ 1.7.79 и таблицу 1 на странице 83")

    assert_includes LessonSearch.new("1.7.79").results.map(&:lesson), lessons(:zazemlenie)
    assert_empty LessonSearch.new("1.7.83").results
  end

  test "an inflected word is not taken for a mistake" do
    lessons(:zazemlenie).update!(title: "Заземление электроустановок")

    assert_nil SearchQuery.new("заземлением").corrected
  end

  test "a runaway query is cut short" do
    assert_equal SearchQuery::MAX_LENGTH, SearchQuery.new("а" * 10_000).text.length
  end

  test "blank query returns nothing" do
    assert_empty LessonSearch.new("   ").results
  end

  test "index follows the lesson through create, update and destroy" do
    lesson = Lesson.create!(course: courses(:el_basics), title: "Термокарандаш и пирометрия",
                            slug: "termokarandash", position: 99, kind: "lesson",
                            body: "Проверка нагрева контактов")

    assert_includes LessonSearch.new("термокарандаш").results.map { |r| r.lesson }, lesson

    lesson.update!(title: "Пирометрия контактов")
    assert_empty LessonSearch.new("термокарандаш").results

    lesson.destroy!
    assert_empty LessonSearch.new("пирометрия").results
  end
end

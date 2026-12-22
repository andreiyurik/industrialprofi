require "test_helper"

class PathTest < ActiveSupport::TestCase
  # Validations

  test "valid with required attributes" do
    path = Path.new(title: "Токарь", slug: "tokar", status: "published")
    assert path.valid?
  end

  test "invalid without title" do
    path = Path.new(slug: "no-title", status: "published")
    assert_not path.valid?
    assert path.errors[:title].any?
  end

  test "field is industry or hobby" do
    path = paths(:electrician)
    assert_equal "industry", path.field
    path.field = "leisure"
    assert_not path.valid?
  end

  test "auto-generates a slug from the title when blank" do
    path = Path.new(title: "Новый Электрик", status: "published")
    assert path.valid?
    assert_equal "novyy-elektrik", path.slug
  end

  test "slug must be unique" do
    path = Path.new(title: "Другой электрик", slug: paths(:electrician).slug, status: "published")
    assert_not path.valid?
    assert path.errors[:slug].any?
  end

  test "slug rejects invalid format" do
    %w[UPPER with_underscore кириллица .dot -leading trailing-].each do |bad_slug|
      path = Path.new(title: "Test", slug: bad_slug, status: "published")
      assert_not path.valid?, "Expected slug '#{bad_slug}' to be invalid"
    end
  end

  test "slug accepts valid format" do
    %w[tokar-test my-path abc-123 a].each do |good_slug|
      path = Path.new(title: "Test", slug: good_slug, status: "published")
      assert path.valid?, "Expected slug '#{good_slug}' to be valid, got: #{path.errors.full_messages}"
    end
  end

  test "invalid with unknown status" do
    path = Path.new(title: "Bad", slug: "bad-status", status: "archived")
    assert_not path.valid?
    assert path.errors[:status].any?
  end

  test "position must be non-negative" do
    path = Path.new(title: "Test", slug: "neg-pos", status: "published", position: -1)
    assert_not path.valid?
    assert path.errors[:position].any?
  end

  # Scopes

  test ".published returns only published paths" do
    published = Path.published
    assert_includes published, paths(:electrician)
    assert_includes published, paths(:welder)
    assert_not_includes published, paths(:draft_path)
  end

  test ".official returns paths without author" do
    official = Path.official
    assert_includes official, paths(:electrician)
    assert_not_includes official, paths(:draft_path)
  end

  test ".community returns paths with author" do
    community = Path.community
    assert_includes community, paths(:draft_path)
    assert_not_includes community, paths(:electrician)
  end

  test ".ordered sorts by position" do
    ordered = Path.ordered.to_a
    positions = ordered.map(&:position)
    assert_equal positions.sort, positions
  end

  # Associations

  test "has many lessons" do
    assert_equal 4, paths(:electrician).lessons.count
  end

  test "has many courses" do
    assert_equal 3, paths(:electrician).courses.count
  end

  test "destroying path destroys lessons" do
    assert_difference "Lesson.count", -4 do
      paths(:electrician).destroy
    end
  end

  test "destroying path destroys courses" do
    assert_difference "Course.count", -3 do
      paths(:electrician).destroy
    end
  end

  # Counter cache

  test "lessons_count tracks lesson creation" do
    path = Path.create!(title: "Тест", slug: "test-cc", status: "published")
    assert_equal 0, path.lessons_count
    course = path.courses.create!(title: "Курс", slug: "test-cc-course", position: 1)
    course.lessons.create!(title: "Урок 1", slug: "cc-1", position: 1)
    assert_equal 1, path.reload.lessons_count
  end

  test "courses_count tracks course creation" do
    path = Path.create!(title: "Тест2", slug: "test-cc2", status: "published")
    assert_equal 0, path.courses_count
    path.courses.create!(title: "Курс", slug: "test-cc2-course", position: 1)
    assert_equal 1, path.reload.courses_count
  end

  # to_param

  test "to_param returns slug" do
    assert_equal "elektrik", paths(:electrician).to_param
  end

  # Curators (every active grant holder — a public role, not an opt-in)

  test "curators are the active holders of a grant on the profession" do
    assert_equal [ users(:editor) ], paths(:electrician).curators.to_a
    # editor maintains electrician, not welder (see editorships fixture)
    assert_not_includes paths(:welder).curators, users(:editor)

    users(:editor).suspend!
    assert_empty paths(:electrician).reload.curators, "a suspended curator leaves the map"
  end

  test "contributors are counted by person, not by accepted row" do
    path = paths(:electrician)
    lesson_suggestions(:approved_suggestion).update_columns(user_id: users(:member).id)
    2.times { |i| LessonSuggestion.create!(lesson: lessons(:pteep), body_markdown: "ещё #{i}", section: "body", author_name: "Иван", status: "approved", user_id: users(:member).id) }
    LessonSuggestion.create!(lesson: lessons(:pteep), body_markdown: "гость", section: "body", author_name: "Пётр Гость", status: "approved")
    LessonSuggestion.create!(lesson: lessons(:pteep), body_markdown: "гость снова", section: "body", author_name: "Пётр Гость", status: "approved")

    assert_equal 2, path.contributors.count
    assert_equal [ users(:member) ], path.contributors.faces.to_a
    assert_equal [ "Пётр Гость" ], path.contributors.guests
  end

  test "counts promise only what a guest can open" do
    path = lessons(:pteep).path
    open_lessons = path.lessons.publicly_visible.group(:kind).count
    path.courses.create!(title: "Черновая глава", slug: "chernovaya-glava", status: "draft", position: 99)
        .lessons.create!(title: "Скрытая", slug: "skrytaya", position: 99)

    assert_equal open_lessons, Path.open_lesson_counts[path.id]
    assert_equal open_lessons, path.inventory.counts
  end
end

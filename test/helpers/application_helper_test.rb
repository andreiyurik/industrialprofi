require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "markdown renders bold text" do
    assert_includes markdown("**bold**"), "<strong>"
  end

  test "markdown renders a header-only table as a table with an empty row" do
    html = markdown("Таблица:\n\n| Имя тега | Тип |\n|----------|-----|\n\nДальше.\n")

    assert_includes html, "<th>Имя тега</th>"
    assert_select Nokogiri::HTML5.fragment(html), "tbody tr", 1
    assert_not_includes html, "|—"
  end

  test "markdown leaves table separators inside code blocks alone" do
    assert_not_includes markdown("```\n~~~\n| a | b |\n|---|---|\n```\n"), "| | |"
    assert_not_includes markdown("text\n\n    | a | b |\n    |---|---|\n\nafter\n"), "| | |"
  end

  test "markdown completes header-only tables of every separator style" do
    [ "| a | b |\n|:--|--:|\n", "a | b\n--- | ---\n", "> | a | b |\n> |---|---|\n", "````\n```\n````\n\n| a | b |\n|---|---|\n" ].each do |source|
      cells = Nokogiri::HTML5.fragment(markdown(source))
      assert_equal 2, cells.css("th").size, source
      assert_equal 2, cells.css("tbody td").size, source
    end
  end

  # In dev/prod Propshaft raises on a missing asset (a not-yet-drawn "TODO-*.png");
  # the helper must swallow that and render a placeholder, not 500 the lesson.
  # (The test-env resolver is lenient and won't raise, so we force it.)
  test "safe_remote_image_tag renders a placeholder when the image asset is missing" do
    missing = Struct.new(:url, :width, :height, :caption).new("TODO-x.png", nil, nil, nil)
    define_singleton_method(:image_tag) { |*, **| raise Propshaft::MissingAssetError.new("TODO-x.png") }

    html = safe_remote_image_tag(missing)
    assert_includes html, "attachment__missing"
    assert_includes html, I18n.t("lessons.image_pending")
  end

  test "a rich-text placeholder renders the pending box with a fill link, not the brief as caption" do
    lesson = lessons(:pteep)
    lesson.update!(rich_body: %(<action-text-attachment url="TODO-shema.png" caption="Схема допуска" content-type="image/png"></action-text-attachment>))

    html = lesson_content(lesson, :body)
    assert_includes html, "attachment__missing"
    assert_includes html, new_admin_lesson_illustration_path(lesson_slug: lesson.slug, src: "TODO-shema.png")
    assert_not_includes html, "attachment__caption"
  end

  test "cached lesson content is kept per locale" do
    lesson = lessons(:pteep)
    lesson.update!(body: "![Схема](TODO-shema.png)")

    with_memory_cache do
      I18n.with_locale(:en) { @lesson_content = nil; assert_includes lesson_content(lesson, :body), "Illustration coming soon" }
      I18n.with_locale(:ru) { @lesson_content = nil; assert_includes lesson_content(lesson, :body), "Иллюстрация готовится" }
    end
  end

  test "a placeholder: src links its fill screen by src, in Markdown and rich text alike" do
    lesson = lessons(:pteep)
    fill_path = new_admin_lesson_illustration_path(lesson_slug: lesson.slug, src: "placeholder: щит (вид спереди) & автомат")

    lesson.update!(body: "![Щит & автомат](placeholder: щит (вид спереди) & автомат)")
    assert_includes lesson_content(lesson, :body), ERB::Util.html_escape(fill_path)

    lesson.update!(rich_body: %(<action-text-attachment url="#{ERB::Util.url_encode("placeholder: щит (вид спереди) & автомат")}" caption="Щит" content-type="image/png"></action-text-attachment>))
    @lesson_content = nil
    assert_includes lesson_content(lesson, :body), ERB::Util.html_escape(fill_path)
  end

  test "a remote image with a non-UTF-8 escaped url still renders" do
    lesson = lessons(:pteep)
    lesson.update!(rich_body: %(<action-text-attachment url="https://example.ru/%CF%F0%E8.jpg" content-type="image/jpeg"></action-text-attachment>))

    assert_includes lesson_content(lesson, :body), "https://example.ru/%CF%F0%E8.jpg"
  end

  test "an uncaptioned image shows no filename or size to readers" do
    lesson = lessons(:pteep)
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("cover.png").open,
      filename: "IMG_2034.png", content_type: "image/png")
    lesson.update!(rich_body: ActionText::Attachment.from_attachable(blob).to_html)

    html = lesson_content(lesson, :body)
    assert_includes html, "<img"
    assert_not_includes html, "attachment__caption"
  end

  test "markdown renders heading" do
    result = markdown("## Title")
    assert_includes result, "<h2"
    assert_includes result, "Title"
  end

  test "markdown with fill_links_for adds a fill link to a pending illustration" do
    lesson = lessons(:pteep)
    html = markdown("![Схема допуска](TODO-elektrik-dopusk.png)", fill_links_for: lesson)

    assert_includes html, "attachment__missing"
    assert_includes html, "attachment__fill"
    assert_includes html, new_admin_lesson_illustration_path(lesson_slug: lesson.slug, src: "TODO-elektrik-dopusk.png")
  end

  test "markdown links a placeholder: src to its fill screen by src" do
    lesson = lessons(:pteep)
    html = markdown("![Стенд](placeholder: фото стенда)", fill_links_for: lesson)

    assert_includes html, new_admin_lesson_illustration_path(lesson_slug: lesson.slug, src: "placeholder: фото стенда")
  end

  # The link must never leak into content that gets STORED — the suggestion
  # editor and admin markdown→rich conversion call markdown() without the option.
  test "markdown without fill_links_for renders the pending box with no link" do
    html = markdown("![Схема](TODO-shema.png)")

    assert_includes html, "attachment__missing"
    assert_not_includes html, "attachment__fill"
  end

  test "markdown wraps a standalone image and its caption in one figure" do
    result = markdown("![схема](/lesson-images/net.svg)\n\n*Рис. 1. Сеть АСУ ТП.*")
    assert_includes result, '<figure class="prose-figure">'
    assert_includes result, "<img"
    assert_includes result, '<figcaption class="prose-figure__caption">Рис. 1. Сеть АСУ ТП.</figcaption>'
    # The caption is adopted into the figure, not left as a separate paragraph.
    assert_not_includes result, "<p><em>Рис. 1."
  end

  test "markdown wraps the caption even when it sits on the next line (no blank line)" do
    # How lessons are actually authored: image then *Рис…* directly below, so
    # kramdown joins them in one <p> with a <br>. The caption must still become a
    # <figcaption>, not stay as large inline italic body text.
    result = markdown("![схема](/lesson-images/net.svg)\n*Рис. 2. Сеть АСУ ТП.*")
    assert_includes result, '<figcaption class="prose-figure__caption">Рис. 2. Сеть АСУ ТП.</figcaption>'
    assert_not_includes result, "<br"
  end

  test "markdown wraps a caption-less image in a figure too" do
    result = markdown("![схема](/lesson-images/net.svg)")
    assert_includes result, '<figure class="prose-figure">'
    assert_not_includes result, "<figcaption"
  end

  test "markdown leaves an inline image untouched" do
    result = markdown("Вот картинка ![x](/a.png) внутри текста.")
    assert_not_includes result, "prose-figure"
  end

  test "a not-yet-drawn TODO placeholder renders a calm stand-in, never a broken img" do
    result = markdown("![Схема щита](TODO-elektrik-shchit.png)\n\n*Рис. 1. Щит.*")
    assert_includes result, "attachment__missing"
    assert_includes result, "Иллюстрация готовится"
    assert_includes result, "prose-figure--pending"
    assert_includes result, 'aria-label="Схема щита"' # the illustrator brief survives
    assert_not_includes result, "<img" # no 404-ing image tag reaches the reader
  end

  test "a bare 'placeholder:' src (stripped by the sanitizer) also becomes a stand-in" do
    result = markdown("![Схема](placeholder: художник рисует щит)")
    assert_includes result, "attachment__missing"
    assert_not_includes result, "<img"
  end

  test "markdown renders links" do
    result = markdown("[link](https://example.com)")
    assert_includes result, '<a href="https://example.com"'
  end

  test "markdown highlights Structured Text through Rouge's IEC 61131-3 lexer" do
    result = markdown("```iecst\nIF Start AND NOT Stop THEN Motor := TRUE; END_IF\n```")
    assert_includes result, '<pre class="highlight">'
    assert_includes result, '<span class="k">IF</span>'     # keyword tokenized
    assert_includes result, '<span class="o">AND</span>'    # operator tokenized
  end

  test "markdown renders code blocks" do
    result = markdown("```ruby\nputs 'hi'\n```")
    assert_includes result, "<code"
  end

  test "markdown renders a typed callout with label" do
    result = markdown("> [!СОВЕТ]\n> Полезный совет.\n")
    assert_includes result, 'class="callout callout--tip"'
    assert_includes result, "Совет"
    assert_includes result, "Полезный совет."
  end

  test "callout body has no leading <br> from the GFM hard break" do
    # `[!ТИП]` and the body sit on two `>` lines; kramdown joins them with a
    # <br> that must be stripped, or it renders as a blank first line.
    result = markdown("> [!СОВЕТ]\n> Текст совета.\n")
    assert_no_match %r{<p>\s*<br}, result
    assert_includes result, "<p>Текст совета."
  end

  test "enrich_prose upgrades a Lexxy-style blockquote into a typed callout" do
    # A lesson edited in Lexxy stores a quote as <blockquote><p>…</p></blockquote>;
    # the marker on the first line must drive the same coloured callout the
    # markdown path produces, so authoring in either editor renders identically.
    html = "<blockquote><p>[!ВАЖНО] Группа III не даёт права работать в 6–10 кВ.</p></blockquote>"
    result = enrich_prose(html)
    assert_includes result, 'class="callout callout--important"'
    assert_includes result, "Важно"
    assert_includes result, "Группа III не даёт права работать в 6–10 кВ."
  end

  test "enrich_prose leaves an unmarked blockquote as a plain quote" do
    html = "<blockquote><p>Обычная цитата без маркера.</p></blockquote>"
    result = enrich_prose(html)
    assert_includes result, "<blockquote>"
    assert_not_includes result, "callout"
  end

  test "answers fold under a closed toggle up to the next heading" do
    page = Nokogiri::HTML5.fragment(markdown("Вопрос\n\n### Ответы\n\n1. Обрыв\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n## Дальше\n\nТекст\n"))
    answers = page.at_css("details.answers")

    assert_nil answers["open"]
    assert_equal I18n.t("lessons.show_answers"), answers.at_css("summary .answers__show").text
    assert_equal "Обрыв", answers.at_css("li").text.strip
    assert answers.at_css(".prose-table table")
    assert_not_includes answers.text, "Дальше"
    assert_not_includes answers.text, "Вопрос"
    assert_empty page.css("h3")
  end

  test "markdown returns empty string for nil" do
    assert_equal "", markdown(nil)
  end

  test "markdown returns empty string for blank" do
    assert_equal "", markdown("")
    assert_equal "", markdown("   ")
  end

  private
    def with_memory_cache
      original = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      yield
    ensure
      Rails.cache = original
    end
end

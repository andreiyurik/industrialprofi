require "test_helper"

class EditorMarkupTest < ActionView::TestCase
  include ApplicationHelper

  BODY = <<~MARKDOWN
    ## Насос

    | Схема | Цена |
    |---|---|
    | Одна труба | **низкая** |

    ![Гребёнка](/lesson-images/manifold.webp)
    *Узел. Фото: Tetris L, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0).*

    ```ruby
    puts 1

    puts 2
    ```
  MARKDOWN

  EDITED = <<~HTML.delete("\n")
    <h2>Насос</h2>
    <figure class="lexxy-content__table-wrapper"><table><tbody>
    <tr><th class="lexxy-content__table-cell--header"><p>Схема</p></th><th class="lexxy-content__table-cell--header"><p>Цена</p></th></tr>
    <tr><td><p>Одна труба</p></td><td><p><strong>низкая</strong></p></td></tr></tbody></table></figure>
    <action-text-attachment url="/lesson-images/manifold.webp" alt="" caption="Узел. Фото: Tetris L, CC BY-SA 3.0." content-type="image/webp" filename="" presentation="gallery"></action-text-attachment>
    <pre data-language="javascript" data-highlight-language="javascript">puts 1<br><br>puts 2</pre>
  HTML

  test "an article saved from the editor renders exactly as it did from Markdown" do
    lesson = lessons(:pteep)
    lesson.update!(body: BODY)
    before = lesson_content(lesson, :body)

    lesson.rich_body = EDITED
    lesson.save!
    @lesson_content = nil

    assert_equal squeeze(before), squeeze(lesson_content(lesson.reload, :body))
  end

  test "a caption the editor's author rewrote replaces the old one" do
    html = EditorMarkup.new(EDITED.sub("Узел.", "Коллектор."), source: plain_markdown(BODY)).to_html

    assert_includes html, "<em>Коллектор. Фото: Tetris L, CC BY-SA 3.0.</em>"
  end

  test "comparing an untouched text with its Markdown shows no change" do
    edited = EditorMarkup.new(EDITED, source: plain_markdown(BODY)).to_html

    assert RevisionDiff.new(Markdown.to_html(BODY), edited).identical?
  end

  test "an uploaded picture keeps the resized figure the server renders" do
    html = %(<action-text-attachment sgid="abc" url="/rails/a.png"><figure><img src="/rails/a.webp" width="10"></figure></action-text-attachment>)

    assert_equal html, EditorMarkup.new(html).to_html
  end

  test "a language the author picked stays for the highlighter" do
    html = '<pre data-language="st">IF ready THEN<br>END_IF</pre>'

    assert_equal html, EditorMarkup.new(html).to_html
  end

  private
    def squeeze(html) = html.gsub(/>\s+/, ">").gsub(/\s+</, "<").gsub(%r{<br ?/?>}, "<br>")
end

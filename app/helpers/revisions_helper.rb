module RevisionsHelper
  # Tags/attrs a lesson section can legitimately use (prose + callouts + tables).
  # A reader's proposed_html may carry raw HTML (kramdown passes it through) — sanitize before rendering.
  PROSE_TAGS = %w[p br hr h2 h3 h4 strong em b i u s del ins ul ol li blockquote
                  pre code a img figure figcaption div span table thead tbody tr th td].freeze
  PROSE_ATTRS = %w[href src alt title class colspan rowspan].freeze

  def inline_diff(before_html, after_html)
    RevisionDiff.new(before_html, after_html).to_html
  end

  # The reviewer sees the text as readers will, drawings included.
  def review_prose(html, lesson, section)
    enrich_prose(safe_prose(editor_prose(html, lesson, section))).html_safe
  end

  def safe_prose(html)
    sanitize(html, tags: PROSE_TAGS, attributes: PROSE_ATTRS)
  end

  def revision_editor(revision)
    revision.editor_name.presence || t("revisions.by_admin")
  end

  def revision_date_heading(date)
    case date
    when Date.current     then t("revisions.dates.today")
    when Date.current - 1 then t("revisions.dates.yesterday")
    else l(date)
    end
  end
end

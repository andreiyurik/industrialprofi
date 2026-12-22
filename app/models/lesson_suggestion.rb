class LessonSuggestion < ApplicationRecord
  # Status lifecycle + close-the-loop machinery (shared with ResourceSuggestion).
  include SuggestionModeration

  belongs_to :lesson

  has_rich_text :rich_body

  validate :body_content_present
  validates :section, inclusion: { in: %w[body task description] }

  # HTML regardless of rich-text vs markdown-fallback submission.
  def proposed_html
    if rich_body.present?
      rich_body.body.to_html
    else
      Markdown.to_html(body_markdown)
    end
  end

  # True when the section moved on since this suggestion's base was captured.
  def stale?
    return false if base_content.blank?

    current = lesson.section_html(section)
    !RevisionDiff.new(base_content, current).identical? || figures(base_content) != figures(current)
  end

  def self.digest(html) = Digest::SHA256.hexdigest(html.to_s)

  # Figures the current text has and the proposed one lost.
  def lost_figures
    [ figure_count(lesson.section_html(section)) - figure_count(proposed_html), 0 ].max
  end

  # Never matches a real text, so a suggestion with an unknown base always counts as stale.
  UNKNOWN_BASE = "<p>base unknown</p>".freeze

  # Snapshot for #stale? of the text the author opened, which may have changed while they wrote.
  def capture_base_content(opened_digest = nil)
    return unless LessonRevision::SECTIONS.include?(section)

    current = lesson.section_html(section)
    self.base_content = opened_digest.blank? || opened_digest == self.class.digest(current) ? current : UNKNOWN_BASE
  end

  private
    def figure_count(html) = figures(html).size

    def figures(html)
      Nokogiri::HTML5.fragment(html).css("img, action-text-attachment").map { |node| node["src"] || node["url"] || node["sgid"] }
    end

    def body_content_present
      errors.add(:rich_body, :blank) if rich_body.blank? && body_markdown.blank?
    end
end

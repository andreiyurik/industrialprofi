require "cgi"

# Word-level diff via LCS on whitespace-tokenized text; every token is HTML-escaped before
# wrapping in <ins>/<del>, so the output is safe to render. No external library needed for lesson-sized text.
class RevisionDiff
  def initialize(before_html, after_html)
    @before = tokenize(plain_text(before_html))
    @after  = tokenize(plain_text(after_html))
  end

  def to_html
    segments.map do |op, text|
      escaped = CGI.escapeHTML(text)
      case op
      when :eq  then escaped
      when :del then "<del>#{escaped}</del>"
      when :ins then "<ins>#{escaped}</ins>"
      end
    end.join.html_safe
  end

  # True when the two snapshots carry the same words (whitespace-insensitive).
  def identical?
    @before == @after
  end

  private
    # Collapses the raw LCS script into runs of the same op — one <ins>/<del> per change, not per word.
    def segments
      raw = edit_script
      raw.each_with_object([]) do |(op, text), acc|
        if acc.last && acc.last[0] == op
          acc.last[1] += text
        else
          acc << [ op, text ]
        end
      end
    end

    def edit_script
      a, b = @before, @after
      lcs = lcs_table(a, b)
      script = []
      i = 0
      j = 0
      while i < a.length && j < b.length
        if a[i] == b[j]
          script << [ :eq, a[i] ]
          i += 1
          j += 1
        elsif lcs[i + 1][j] >= lcs[i][j + 1]
          script << [ :del, a[i] ]
          i += 1
        else
          script << [ :ins, b[j] ]
          j += 1
        end
      end
      script.concat(a[i..].map { |t| [ :del, t ] }) if i < a.length
      script.concat(b[j..].map { |t| [ :ins, t ] }) if j < b.length
      script
    end

    def lcs_table(a, b)
      table = Array.new(a.length + 1) { Array.new(b.length + 1, 0) }
      (a.length - 1).downto(0) do |i|
        (b.length - 1).downto(0) do |j|
          table[i][j] = if a[i] == b[j]
            table[i + 1][j + 1] + 1
          else
            [ table[i + 1][j], table[i][j + 1] ].max
          end
        end
      end
      table
    end

    # Split into words and whitespace runs, keeping both so the text reconstructs.
    def tokenize(text)
      text.scan(/\S+|\s+/)
    end

    BLOCK = %r{\s*</?(?:p|div|ul|ol|li|h[1-6]|blockquote|table|thead|tbody|tr|figure|figcaption|pre|hr)\b[^>]*>\s*}i
    LINE_BREAK = %r{[^\S\n]*<br\b[^>]*>\n?}i
    CELL_START = %r{\s*<t[dh]\b[^>]*>\s*(?:<p>\s*)?}i
    CELL_END = %r{\s*(?:</p>\s*)?</t[dh]>\s*}i

    # Line breaks come from the markup alone: the editor and Markdown space the same text differently.
    def plain_text(html)
      return "" if html.blank?

      lines = html.to_s.gsub(CELL_START, "").gsub(CELL_END, " | ").gsub(LINE_BREAK, "\n").gsub(BLOCK, "\n")
      text = CGI.unescapeHTML(ActionController::Base.helpers.strip_tags(lines))
      text.gsub(/[^\S\n]*\n(?:[^\S\n]*\n)*/, "\n").strip
    end
end

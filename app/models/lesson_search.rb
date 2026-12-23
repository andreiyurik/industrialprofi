# No ActiveRecord model for the virtual table — all FTS SQL lives here.
class LessonSearch
  LIMIT = 25
  SNIPPET_WORDS = 20
  # bm25 weights (title, description, body) — a title hit should outrank a passing mention.
  RANKING = "bm25(lesson_search_index, 8.0, 4.0, 1.0, 0.0)"

  Result = Data.define(:lesson, :snippet)

  class << self
    def index(lesson)
      remove(lesson.id)
      connection.execute(sanitize(<<~SQL, lesson.id, lesson.title, *indexable_sections(lesson)))
        INSERT INTO lesson_search_index (lesson_id, title, description, body)
        VALUES (?, ?, ?, ?)
      SQL
    end

    def remove(lesson_id)
      connection.execute(sanitize("DELETE FROM lesson_search_index WHERE lesson_id = ?", lesson_id))
    end

    def rebuild
      connection.execute("DELETE FROM lesson_search_index")
      Lesson.with_all_rich_text.find_each { |lesson| index(lesson) }
      Lesson.count
    end

    def sanitize(sql, *values)
      ActiveRecord::Base.sanitize_sql_array([ sql, *values ])
    end

    def connection = ActiveRecord::Base.connection

    private
      def indexable_sections(lesson)
        [ section_text(lesson, :description),
          [ section_text(lesson, :body), section_text(lesson, :task) ].compact_blank.join("\n\n") ]
      end

      def section_text(lesson, section)
        rich = lesson.public_send(:"rich_#{section}")
        rich.present? ? rich.to_plain_text : strip_markdown(lesson.public_send(section))
      end

      def strip_markdown(text)
        text.to_s
            .gsub(/!\[[^\]]*\]\([^)]*\)/, " ")
            .gsub(/\[([^\]]*)\]\([^)]*\)/, '\1')
            .gsub(/^#+\s+/, "")
            .gsub(/[*_`>|]/, " ")
            .squeeze(" ")
      end
  end

  # The query that actually found something, when it isn't the one typed.
  attr_reader :understood_as

  def initialize(query)
    @query = SearchQuery.new(query)
  end

  def results = @results ||= find

  # Nothing holds every word, so these hold only some of them.
  def loose? = !!@loose

  private
    def find
      return [] if @query.blank?

      exact = search(all_terms(@query))
      return exact if exact.any?

      [ @query.in_book_words, @query.relayouted, @query.corrected, @query.relayouted&.corrected ].compact.each do |guess|
        found = search(all_terms(guess))
        next if found.empty?

        @understood_as = guess.text
        return found
      end

      @loose = @query.terms.many?
      @loose ? search(any_term(@query)) : []
    end

    def search(match_expression)
      return [] if match_expression.blank?

      rows = self.class.connection.select_all(self.class.sanitize(<<~SQL, match_expression))
        SELECT lesson_search_index.lesson_id AS lesson_id,
               snippet(lesson_search_index, 2, '<mark>', '</mark>', '…', #{SNIPPET_WORDS}) AS snippet
        FROM lesson_search_index
        JOIN lessons ON lessons.id = lesson_search_index.lesson_id
        JOIN courses ON courses.id = lessons.course_id AND courses.status = 'published'
        JOIN paths   ON paths.id   = lessons.path_id   AND paths.status = 'published'
        WHERE lesson_search_index MATCH ?
        ORDER BY #{RANKING}
        LIMIT #{LIMIT}
      SQL

      lessons = Lesson.where(id: rows.map { |row| row["lesson_id"] })
                      .includes(:course, :path).index_by(&:id)
      rows.filter_map do |row|
        lesson = lessons[row["lesson_id"]]
        Result.new(lesson: lesson, snippet: row["snippet"]) if lesson
      end
    end

    # Each word quoted so FTS operators (NEAR/OR/-) stay inert; prefix-matched for morphology.
    def all_terms(query) = query.terms.map { |term| %("#{term}"*) }.join(" ")

    # Short words and bare numbers match half the catalog once they stand alone.
    def any_term(query) = query.terms.select { |term| term.match?(/\p{L}{3,}/) }.map { |term| %("#{term}"*) }.join(" OR ")
end

# What the reader meant: the same words typed in the wrong layout or with a slip of the finger.
class SearchQuery
  LATIN = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`"
  CYRILLIC = "йцукенгшщзхъфывапролджэячсмитьбюё"
  # A dotted or dashed number stays whole, so «1.7.83» can't match 1.7.79.
  TERM = /\p{Word}+(?:[.\-–]\p{Word}+)*/
  MIN_CORRECTABLE = 5

  attr_reader :text

  def initialize(text)
    @text = text.to_s.strip
  end

  def terms = @terms ||= @text.scan(TERM).first(8)
  def blank? = terms.empty?

  def relayouted
    typed = @text.downcase
    return if typed.match?(/\p{Cyrillic}/) || !typed.match?(/[a-z]/)

    self.class.new(typed.tr(LATIN, CYRILLIC))
  end

  def corrected
    words = terms.map { |term| correct(term) }
    self.class.new(words.join(" ")) unless words == terms
  end

  private
    def correct(term)
      return term if term.length < MIN_CORRECTABLE || term.match?(/\d/)

      word = term.downcase
      return term if vocabulary.any? { |known| known.start_with?(word) }

      DidYouMean::SpellChecker.new(dictionary: vocabulary).correct(word).first || term
    end

    def vocabulary
      @vocabulary ||= Rails.cache.fetch([ "search_vocabulary", Lesson.maximum(:updated_at).to_f, Lesson.count ]) do
        Lesson.publicly_visible.pluck(:title, :description).flatten.compact
              .flat_map { |text| text.downcase.scan(/\p{L}{#{MIN_CORRECTABLE},}/) }.uniq
      end
    end
end

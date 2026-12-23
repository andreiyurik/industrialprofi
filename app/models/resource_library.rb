class ResourceLibrary
  NOTABLE_USAGE = 3

  # Internal authoring notes leaked into titles; stripped from display and ignored when deduping.
  AUTHORING_NOTE = /\s*\((?:для аудита|для самопроверки|аудит|черновик)\)\s*/i

  NORM_NUMBER = /
    (?<![[:alnum:]])(?:
      (?:ГОСТ|СП|СНиП|СанПиН|ВСН|РД|ПБ|ОСТ|ТР\s+ТС|ISO|IEC|EN)(?:\s+(?:Р|ISO|IEC|EN|ИСО|МЭК|ИСО\/МЭК|ISO\/IEC))*\s+\d[\d.\-–\/]*\d
      | №\s*\d+(?:н|\/пр)(?![[:alnum:]])
    )/xi
  NORM_DATE = /от\s+(\d{2}\.\d{2}\.\d{4})/
  # Lessons cite a chapter of the document; the library lists the document.
  CITED_PART = /(?:[,.]?\s+(?:—\s+)?(?:раздел|глава|пункт|приложени|п\.|пп\.)|(?:,|\s+—)\s+требования к|\s+\((?:раздел|глава|п\.|пп\.)).*\z/i
  # "Приказ Минтруда № … от …" with nothing said about its subject.
  BARE_LENGTH = 32
  REVISION = /\(ред\.[^)]*\)/i
  REPLACED_NORM = /\(актуализированная редакция[^)]*\)/i

  # Bump when Entry's shape changes — Solid Cache survives deploys.
  CACHE_VERSION = 3

  Entry = Struct.new(:url, :title, :kind, :required, :lessons, keyword_init: true) do
    def required? = required
    def lesson_count = lessons.size
    def notable? = lesson_count >= NOTABLE_USAGE
  end

  LessonRef = Struct.new(:slug, :title, keyword_init: true)

  def self.for(path: nil, version: nil) = new(path:, version:).entries

  def self.version(locale: I18n.locale)
    scope = Resource.published.where(paths: { locale: locale })
    [ scope.count, scope.maximum(:updated_at)&.to_f ]
  end

  def self.search(text, limit: 5)
    words = text.to_s.downcase.scan(SearchQuery::TERM)
    return [] if words.join.length < 3

    self.for.select { |entry| words.all? { |word| entry.title.downcase.include?(word) } }.first(limit)
  end

  def initialize(path:, version: nil)
    @path = path
    @version = version
  end

  def entries
    Rails.cache.fetch(cache_key) { build }
  end

  private
    def build
      keyed = rows.group_by { |row| dedup_key(row[1]) }.reject { |key, _group| key.blank? }
      join_partial_names(keyed)
          .map { |_key, group| merge(group) }
          .sort_by { |entry| [ entry.required? ? 0 : 1, -entry.lesson_count, entry.title.downcase ] }
    end

    # Ministries reuse order numbers: a title without its date, or a standard without its part, joins only when there is no choice.
    def join_partial_names(keyed)
      keyed.keys.grep(/\d\S*\z/).reject { it.include?(" ") }.each do |number|
        fuller = keyed.keys.select { |key| key.match?(/\A#{Regexp.escape(number)} [\d.]+\z/) }
        keyed[fuller.first] += keyed.delete(number) if fuller.one?
      end
      keyed
    end

    def merge(group)
      best = group.max_by { |(url, _t, _k, required, _s, _lt)| [ url.present? ? 1 : 0, type_boolean(required) ? 1 : 0, group.count { |r| r[0] == url } ] }
      lessons = group.map { |(_u, _t, _k, _r, slug, title)| LessonRef.new(slug:, title:) }
                     .uniq(&:slug)
                     .sort_by { |ref| ref.title.to_s.downcase }
      Entry.new(
        url: best[0], kind: best[2], title: shared_title(group),
        required: group.any? { |(_u, _t, _k, required, _s, _lt)| type_boolean(required) },
        lessons: lessons
      )
    end

    def display_title(title)
      title.to_s.gsub(AUTHORING_NOTE, " ").squeeze(" ").strip
    end

    def shared_title(group)
      titles = group.map { |row| display_title(row[1]) }
      return titles.first if titles.uniq.one?

      whole = titles.map { it.remove(REPLACED_NORM).squeeze(" ").strip.sub(CITED_PART, "") }
      named = whole.reject { it.remove(NORM_NUMBER, REVISION).length < BARE_LENGTH }
      (named.presence || whole).tally.max_by { |title, count| [ count, -title.length ] }.first
    end

    # Multi-part standards ("…часть 1"/"часть 2") stay separate.
    def dedup_key(title)
      numbers = title.to_s.remove(REPLACED_NORM).scan(NORM_NUMBER).uniq
      return norm_key(numbers.first, title) if numbers.one?

      display_title(title).downcase.gsub(/[^a-zа-яё0-9]+/, " ").squeeze(" ").strip
    end

    def norm_key(number, title)
      return [ number.gsub(/\s/, "").downcase, title[NORM_DATE, 1] ].compact.join(" ") if number.start_with?("№")

      [ number.downcase.gsub(/[\s–]+/, "-"), title[/часть\s+(\d+)/i, 1] ].compact.join(" ")
    end

    def rows
      scope.pluck(
        Arel.sql("resources.url"),
        Arel.sql("resources.title"),
        Arel.sql("resources.kind"),
        Arel.sql("resources.required"),
        Arel.sql("lessons.slug"),
        Arel.sql("lessons.title")
      )
    end

    def scope
      base = Resource.published
      @path ? base.where(lessons: { path_id: @path.id }) : base.where(paths: { locale: I18n.locale })
    end

    def cache_key
      stamp = @version || [ scope.count, scope.maximum(:updated_at)&.to_f ]
      [ "resource_library", CACHE_VERSION, @path&.id || "all:#{I18n.locale}", *stamp ]
    end

    def type_boolean(value) = ActiveModel::Type::Boolean.new.cast(value)
end

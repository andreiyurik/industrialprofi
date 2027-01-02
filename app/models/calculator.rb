class Calculator
  CATEGORIES = %w[electrician kipia photo].freeze

  attr_reader :slug, :category, :lesson_slug, :icon

  def initialize(slug, category:, icon:, lesson: nil)
    @slug = slug
    @category = category
    @icon = icon
    @lesson_slug = lesson
  end

  ALL = [
    new("cable-cross-section", category: "electrician", icon: "ruler",           lesson: "02-vybor-secheniya-kabelya"),
    new("ohms-law",            category: "electrician", icon: "lightning",       lesson: "01-zakon-oma-i-kirkhgofa"),
    new("voltage-drop",        category: "electrician", icon: "trend-down"),
    new("grounding",           category: "electrician", icon: "download-simple", lesson: "03-soprotivlenie-zazemleniya"),
    new("rcd",                 category: "electrician", icon: "shield-check",    lesson: "02-uzo-i-difavtomaty"),
    new("short-circuit",       category: "electrician", icon: "lightning-slash", lesson: "02-vybor-secheniya-kabelya"),
    new("ma-scaling",          category: "kipia",       icon: "waveform",        lesson: "signaly-4-20ma-i-diskretnye"),
    new("pressure",            category: "kipia",       icon: "gauge",           lesson: "datchiki-davleniya-rashoda-urovnya"),
    new("resistance-thermometer", category: "kipia",    icon: "thermometer",     lesson: "datchiki-temperatury"),
    new("measurement-error",   category: "kipia",       icon: "target",          lesson: "metrologiya-poverka-pogreshnost"),
    new("valve-kv",            category: "kipia",       icon: "drop",            lesson: "ispolnitelnye-mehanizmy-i-chastotniki"),
    new("subnet",              category: "kipia",       icon: "tree-structure",  lesson: "osnovy-setey-osi-ip-kabeli"),
    new("modbus-rtu",          category: "kipia",       icon: "arrows-clockwise", lesson: "modbus-registry-adresaciya"),
    new("twisted-pair-line",   category: "kipia",       icon: "plugs-connected", lesson: "osnovy-setey-osi-ip-kabeli"),
    new("hyperfocal",          category: "photo",       icon: "aperture",       lesson: "03-fv-grip-i-giperfokal"),
    new("nd-filter",           category: "photo",       icon: "sun",            lesson: "02-fv-pravilo-180-i-nd"),
    new("crop-factor",         category: "photo",       icon: "frame-corners",  lesson: "02-fv-fokusnoe-eto-tochka-zreniya"),
    new("exposure-ev",         category: "photo",       icon: "sliders",        lesson: "03-fv-skolko-sveta-v-stsene"),
    new("diffraction",         category: "photo",       icon: "atom",           lesson: "03-fv-grip-i-giperfokal"),
    new("golden-hour",         category: "photo",       icon: "sun-horizon",    lesson: "03-fv-efemeridy-i-planirovanie"),
    new("timelapse",           category: "photo",       icon: "film-slate",     lesson: "03-fv-banki-nastroek")
  ].freeze

  # The top search entries in Metrika, plus the electrician's everyday one.
  FEATURED = %w[ma-scaling modbus-rtu twisted-pair-line cable-cross-section].freeze

  def self.all = ALL
  def self.featured = FEATURED.map { find(it) }
  def self.find(slug) = ALL.find { it.slug == slug }

  def self.for_lesson(lesson_slug) = ALL.select { it.lesson_slug == lesson_slug }

  def self.for_path(path)
    slugs = path.lessons.where(slug: ALL.filter_map(&:lesson_slug)).pluck(:slug)
    ALL.select { slugs.include?(it.lesson_slug) }
  end

  # Russian inflects: compare words trimmed of their ending, not substring.
  ENDING = 2
  MIN_STEM = 3

  # Loose search settles for two words, so «сечение кабеля 16 ампер» still finds its calculator.
  def self.search(query, loose: false)
    words = tokenize(query).reject { it.length < 2 }
    return [] if words.empty?

    needed = loose ? [ words.size, 2 ].min : words.size
    ALL.select do |calculator|
      haystack = tokenize("#{calculator.title} #{calculator.tagline}")
      words.count { |word| haystack.any? { same_stem?(word, it) } } >= needed
    end
  end

  def self.tokenize(text) = text.to_s.downcase.scan(/[[:alnum:]]+/)

  def self.same_stem?(one, other)
    length = [ [ one.length, other.length ].min - ENDING, MIN_STEM ].max
    one[0, length] == other[0, length]
  end
  private_class_method :tokenize, :same_stem?

  def self.grouped = listed.group_by(&:category).sort_by { CATEGORIES.index(it.first) }

  # A calculator tied to a hidden profession leaves the index but keeps its page.
  def self.listed
    hidden = Lesson.joins(:path).where(paths: { listed: false }, slug: ALL.filter_map(&:lesson_slug)).pluck(:slug)
    ALL.reject { hidden.include?(it.lesson_slug) }
  end

  CUSTOM = %w[
    cable-cross-section ohms-law voltage-drop grounding ma-scaling resistance-thermometer
    measurement-error subnet twisted-pair-line hyperfocal golden-hour modbus-rtu
  ].freeze

  CITIES = [
    [ "moscow", 55.75, 37.62, 3 ], [ "petersburg", 59.94, 30.31, 3 ], [ "murmansk", 68.97, 33.08, 3 ],
    [ "kazan", 55.8, 49.11, 3 ], [ "sochi", 43.6, 39.73, 3 ], [ "yekaterinburg", 56.84, 60.61, 5 ],
    [ "novosibirsk", 55.03, 82.92, 7 ], [ "irkutsk", 52.29, 104.28, 8 ], [ "vladivostok", 43.12, 131.89, 10 ],
    [ "minsk", 53.9, 27.57, 3 ], [ "almaty", 43.24, 76.89, 5 ], [ "tashkent", 41.3, 69.24, 5 ]
  ].freeze

  # ПУЭ-7 гл. 1.3, трёхжильный кабель: табл. 1.3.6/1.3.7 (в воздухе), 1.3.4/1.3.5 (в одной трубе) — ток, А, по сечению, мм².
  CABLE_NORMS = {
    sections: {
      cu: {
        air: [ [ 1.5, 19 ], [ 2.5, 25 ], [ 4, 35 ], [ 6, 42 ], [ 10, 55 ], [ 16, 75 ], [ 25, 95 ], [ 35, 120 ], [ 50, 145 ], [ 70, 180 ], [ 95, 220 ], [ 120, 260 ] ],
        pipe: [ [ 1.5, 15 ], [ 2.5, 21 ], [ 4, 27 ], [ 6, 34 ], [ 10, 50 ], [ 16, 70 ], [ 25, 85 ], [ 35, 100 ], [ 50, 135 ], [ 70, 175 ], [ 95, 215 ], [ 120, 250 ] ]
      },
      al: {
        air: [ [ 2.5, 19 ], [ 4, 27 ], [ 6, 32 ], [ 10, 42 ], [ 16, 60 ], [ 25, 75 ], [ 35, 90 ], [ 50, 110 ], [ 70, 140 ], [ 95, 170 ], [ 120, 200 ] ],
        pipe: [ [ 2.5, 16 ], [ 4, 21 ], [ 6, 26 ], [ 10, 38 ], [ 16, 55 ], [ 25, 65 ], [ 35, 75 ], [ 50, 105 ], [ 70, 135 ], [ 95, 165 ], [ 120, 190 ] ]
      }
    },
    # Ряд номиналов автоматов по ГОСТ Р 50345 / IEC 60898.
    breakers: [ 6, 10, 16, 20, 25, 32, 40, 50, 63, 80, 100, 125 ]
  }.freeze

  # AWG — Ом/м, медь 20°C; PoE — IEEE 802.3; длина канала — ISO/IEC 11801, ГОСТ Р 53246.
  TWISTED_PAIR_NORMS = {
    awg: [
      { awg: 26, area: 0.129, ohms_per_metre: 0.1345 },
      { awg: 24, area: 0.205, ohms_per_metre: 0.0842 },
      { awg: 23, area: 0.258, ohms_per_metre: 0.0668 },
      { awg: 22, area: 0.326, ohms_per_metre: 0.053 }
    ],
    poe: [
      { std: "af", pairs: 2, current: 0.35, source: 48, minimum: 37 },
      { std: "at", pairs: 2, current: 0.6, source: 50, minimum: 42.5 },
      { std: "bt3", pairs: 4, current: 0.6, source: 50, minimum: 42.5 },
      { std: "bt4", pairs: 4, current: 0.96, source: 52, minimum: 41.1 }
    ],
    channel_metres: 100
  }.freeze

  # ГОСТ 6651-2009: R₀ и коэффициенты уравнения Каллендара–Ван Дюзена по материалу.
  RTD_NORMS = {
    sensors: [
      { type: "pt100", label: "Pt100", r0: 100, material: "pt" },
      { type: "pt500", label: "Pt500", r0: 500, material: "pt" },
      { type: "pt1000", label: "Pt1000", r0: 1000, material: "pt" },
      { type: "100p", label: "100П", r0: 100, material: "p" },
      { type: "50p", label: "50П", r0: 50, material: "p" },
      { type: "100m", label: "100М", r0: 100, material: "m" },
      { type: "50m", label: "50М", r0: 50, material: "m" }
    ],
    materials: {
      pt: { alpha: 0.00385, a: 3.9083e-3, b: -5.775e-7, c: -4.183e-12, range: [ -200, 850 ] },
      p: { alpha: 0.00391, a: 3.9692e-3, b: -5.829e-7, c: -4.3303e-12, range: [ -200, 850 ] },
      m: { alpha: 0.00428, a: 4.28e-3, b: -6.2032e-7, c: 8.5154e-10, range: [ -180, 200 ] }
    }
  }.freeze

  PRESSURE_NORMS = {
    units: [
      { unit: "bar", pascals: 1e5 },
      { unit: "kgf", pascals: 98066.5 },
      { unit: "mpa", pascals: 1e6 },
      { unit: "kpa", pascals: 1e3 },
      { unit: "mmh2o", pascals: 9.80665 },
      { unit: "mmhg", pascals: 133.322 },
      { unit: "atm", pascals: 101325 },
      { unit: "psi", pascals: 6894.757 },
      { unit: "pa", pascals: 1 }
    ]
  }.freeze

  NORMS = {
    "cable-cross-section" => CABLE_NORMS,
    "twisted-pair-line" => TWISTED_PAIR_NORMS,
    "resistance-thermometer" => RTD_NORMS,
    "pressure" => PRESSURE_NORMS
  }.freeze

  def to_param = slug

  def norms = NORMS[slug]

  def formula = slug.gsub(/-([a-z])/) { Regexp.last_match(1).upcase }

  def custom? = CUSTOM.include?(slug)

  def controller = custom? ? "calculators--#{slug}" : "calculator"

  def stimulus_data
    actions = %w[input->%s#compute change->%s#compute click->%s#copy].map { format(it, controller) }
    data = { controller: controller, action: actions.join(" ") }
    data[:calculator_formula_value] = formula unless custom?
    data[:"#{controller}_norms_value"] = norms.to_json if norms
    data
  end

  def title = I18n.t("calculators.#{slug}.title")
  def tagline = I18n.t("calculators.#{slug}.tagline")

  # No memo: calculators are process-wide constants, so a cached lesson would outlive its row.
  def lesson
    Lesson.find_by(slug: lesson_slug) if lesson_slug.present?
  end
end

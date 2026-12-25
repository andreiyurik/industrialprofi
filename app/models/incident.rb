class Incident
  Check = Data.define(:key, :minutes, :dangerous, :options, :expected, :place, :replaces) do
    def predictable? = options.any?
    def interrupts? = replaces.any?
    def predictions = options.map { Prediction.new(check: self, option: it) }
  end
  Prediction = Data.define(:check, :option) do
    def key = "#{check.key}:#{option}"
    def right? = option == check.expected
  end
  Diagnosis = Data.define(:key, :lesson_slug, :proofs)

  Scene = Data.define(:level, :fault, :pumping, :alarm, :rain, :live)

  MODES = %w[watch together solo].freeze
  PENALTY_MINUTES = 5
  PASSPORT_SLUG = "uchebnaya-nasosnaya-stanciya"

  attr_reader :slug, :mode, :lesson_slug, :deadline, :checks, :diagnoses, :answer, :evidence, :expert_route,
    :further_lesson_slugs, :following_slug, :icon, :scene, :figure

  def initialize(slug, mode:, lesson:, deadline:, checks:, diagnoses:, answer:, evidence:, expert_route:, further_lessons:, following: nil,
    icon: "lightning", scene: nil, figure: nil)
    @slug = slug
    @mode = mode
    @lesson_slug = lesson
    @deadline = deadline
    @checks = checks
    @diagnoses = diagnoses
    @answer = answer
    @evidence = evidence
    @expert_route = expert_route
    @further_lesson_slugs = further_lessons
    @following_slug = following
    @icon = icon
    @scene = scene
    @figure = figure
  end

  def self.check(key, minutes, dangerous: false, options: [], expected: nil, place: nil, replaces: [])
    Check.new(key:, minutes:, dangerous:, options:, expected:, place:, replaces:)
  end
  def self.diagnosis(key, lesson: nil, proofs: []) = Diagnosis.new(key:, lesson_slug: lesson, proofs:)
  def self.scene(level:, fault:, pumping: false, alarm: false, rain: false, live: true)
    Scene.new(level:, fault:, pumping:, alarm:, rain:, live:)
  end
  private_class_method :check, :diagnosis, :scene

  ALL = [
    new("uroven-propal",
      icon: "warning",
      scene: scene(level: 1.2, fault: "cable", alarm: true, live: false),
      mode: "watch",
      lesson: "metrologiya-poverka-pogreshnost",
      deadline: 60,
      checks: [
        check("channel", 1, place: "controller"),
        check("cabinet", 3, place: "terminals"),
        check("sensor", 10, place: "sensor")
      ],
      diagnoses: [ diagnosis("broken_cable") ],
      answer: "broken_cable",
      evidence: %w[cabinet sensor],
      expert_route: %w[channel cabinet sensor],
      further_lessons: %w[signaly-4-20ma-i-diskretnye 03-petlevaya-shema-izmeritelnogo-kanala],
      following: "ekran-vret"),
    new("ekran-vret",
      icon: "monitor",
      figure: "level-sensor",
      scene: scene(level: 2.0, fault: "controller", pumping: true),
      mode: "together",
      lesson: "metrologiya-poverka-pogreshnost",
      deadline: 40,
      checks: [
        check("loop", 5, place: "terminals", options: %w[ma107 ma133 ma147], expected: "ma147"),
        check("channel", 2, place: "controller", options: %w[same less], expected: "same"),
        check("scale", 3, place: "controller", options: %w[m2 m3 m4], expected: "m2"),
        check("swap", 40, place: "sensor")
      ],
      diagnoses: [
        diagnosis("sensor", lesson: "metrologiya-poverka-pogreshnost", proofs: %w[loop swap]),
        diagnosis("leak", lesson: "signaly-4-20ma-i-diskretnye", proofs: %w[loop]),
        diagnosis("module", lesson: "signaly-4-20ma-i-diskretnye", proofs: %w[channel]),
        diagnosis("scale_range")
      ],
      answer: "scale_range",
      evidence: %w[scale],
      expert_route: %w[loop channel scale],
      further_lessons: %w[signaly-4-20ma-i-diskretnye uchebnaya-nasosnaya-stanciya],
      following: "posle-dozhdya"),
    new("posle-dozhdya",
      icon: "drop",
      scene: scene(level: 1.5, fault: "box", rain: true),
      mode: "solo",
      lesson: "metrologiya-poverka-pogreshnost",
      deadline: 60,
      checks: [
        check("channel", 2, place: "controller"),
        check("scale", 3, place: "controller"),
        check("loop", 5, place: "terminals"),
        check("display", 10, place: "sensor"),
        check("disconnect", 5, place: "sensor", replaces: %w[channel loop display]),
        check("box", 5, place: "box"),
        check("swap", 40, place: "sensor"),
        check("mask", 2, place: "controller", dangerous: true)
      ],
      diagnoses: [
        diagnosis("sensor", lesson: "metrologiya-poverka-pogreshnost", proofs: %w[swap display]),
        diagnosis("scale_range", lesson: "signaly-4-20ma-i-diskretnye", proofs: %w[scale]),
        diagnosis("module", lesson: "signaly-4-20ma-i-diskretnye", proofs: %w[loop]),
        diagnosis("leakage")
      ],
      answer: "leakage",
      evidence: %w[disconnect],
      expert_route: %w[channel display disconnect box],
      further_lessons: %w[signaly-4-20ma-i-diskretnye 05-klemmnye-shemy-i-vneshnie-provodki podbor-i-podklyuchenie-datchika],
      following: "nasos-stoit"),
    new("nasos-stoit",
      mode: "solo",
      lesson: "programma-upravleniya-nasosom",
      deadline: 40,
      checks: [
        check("inputs", 2),
        check("lt1", 5),
        check("output", 2),
        check("coil", 5),
        check("terminal", 3),
        check("button", 5),
        check("module", 30),
        check("jumper", 1, dangerous: true)
      ],
      diagnoses: [
        diagnosis("level_sensor", lesson: "signaly-4-20ma-i-diskretnye"),
        diagnosis("dry_run", lesson: "uchebnaya-nasosnaya-stanciya"),
        diagnosis("stuck_stop", lesson: "04-relejno-kontaktnye-shemy-shkafa", proofs: %w[button]),
        diagnosis("broken_wire"),
        diagnosis("input_module", lesson: "01-principialnaya-shema-shkafa-avtomatizacii", proofs: %w[terminal module]),
        diagnosis("coil_km1", lesson: "uchebnaya-nasosnaya-stanciya")
      ],
      answer: "broken_wire",
      evidence: %w[terminal button],
      expert_route: %w[inputs terminal button],
      further_lessons: %w[uchebnaya-nasosnaya-stanciya programma-upravleniya-nasosom 07-praktika-prozvonka-cepi-po-klemmniku])
  ].freeze

  def self.all = ALL
  def self.find(slug) = ALL.find { it.slug == slug }
  def self.for_lesson(lesson_slug) = ALL.select { it.lesson_slug == lesson_slug }

  def self.for_path(path) = taught_by(path.lessons)
  def self.in_catalog = taught_by(Lesson.where(path_id: Path.in_catalog.localized.select(:id)))

  def self.taught_by(lessons)
    lesson_slugs = lessons.publicly_visible.where(slug: ALL.map(&:lesson_slug)).pluck(:slug)
    ALL.select { lesson_slugs.include?(it.lesson_slug) }
  end
  private_class_method :taught_by

  def to_param = slug
  def places = checks.filter_map(&:place).uniq
  def watch? = mode == "watch"
  def following = following_slug && self.class.find(following_slug)
  def title = t("title")
  def tagline = t("tagline")
  def t(key, **) = I18n.t("incidents.#{slug}.#{key}", **)

  def t?(key) = I18n.exists?("incidents.#{slug}.#{key}")

  def outcome_text(outcome, part, **)
    I18n.t("incidents.#{slug}.outcomes.#{outcome}.#{part}", default: :"incidents.outcomes.#{outcome}.#{part}", **)
  end

  def step(key) = checks.find { it.key == key } || diagnoses.find { it.key == key }
  def check_for(key) = checks.find { it.key == key }
  def expert_checks = expert_route.map { check_for(it) }

  def investigate(steps) = Investigation.new(self, steps)

  def published_lessons
    slugs = diagnoses.filter_map(&:lesson_slug) + further_lesson_slugs + [ PASSPORT_SLUG ]
    Lesson.where(slug: slugs).includes(:course, :path).select(&:publicly_visible?).index_by(&:slug)
  end
end

class Incident
  Check = Data.define(:key, :minutes, :dangerous)
  Diagnosis = Data.define(:key, :lesson_slug, :proofs)

  PENALTY_MINUTES = 5

  attr_reader :slug, :lesson_slug, :deadline, :checks, :diagnoses, :answer, :evidence, :expert_route, :further_lesson_slugs

  def initialize(slug, lesson:, deadline:, checks:, diagnoses:, answer:, evidence:, expert_route:, further_lessons:)
    @slug = slug
    @lesson_slug = lesson
    @deadline = deadline
    @checks = checks
    @diagnoses = diagnoses
    @answer = answer
    @evidence = evidence
    @expert_route = expert_route
    @further_lesson_slugs = further_lessons
  end

  def self.check(key, minutes, dangerous: false) = Check.new(key:, minutes:, dangerous:)
  def self.diagnosis(key, lesson: nil, proofs: []) = Diagnosis.new(key:, lesson_slug: lesson, proofs:)
  private_class_method :check, :diagnosis

  ALL = [
    new("nasos-stoit",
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

  def to_param = slug
  def title = t("title")
  def tagline = t("tagline")
  def t(key, **) = I18n.t("incidents.#{slug}.#{key}", **)

  def step(key) = checks.find { it.key == key } || diagnoses.find { it.key == key }
  def check_for(key) = checks.find { it.key == key }
  def expert_checks = expert_route.map { check_for(it) }

  def investigate(steps) = Investigation.new(self, steps)

  def published_lessons
    slugs = diagnoses.filter_map(&:lesson_slug) + further_lesson_slugs
    Lesson.where(slug: slugs).includes(:course, :path).select(&:publicly_visible?).index_by(&:slug)
  end
end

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

  Scene = Data.define(:drawing, :level, :fault, :pumping, :alarm, :rain, :live)

  MODES = %w[watch together solo].freeze
  PENALTY_MINUTES = 5
  PASSPORT_SLUG = "uchebnaya-nasosnaya-stanciya"

  attr_reader :slug, :mode, :lesson_slug, :deadline, :checks, :diagnoses, :answer, :evidence, :expert_route,
    :further_lesson_slugs, :following_slug, :icon, :scene, :figure, :passport_slug

  def initialize(slug, mode:, lesson:, deadline:, checks:, diagnoses:, answer:, evidence:, expert_route:, further_lessons:, following: nil,
    icon: "lightning", scene: nil, figure: nil, passport: nil)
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
    @passport_slug = passport
  end

  def self.check(key, minutes, dangerous: false, options: [], expected: nil, place: nil, replaces: [])
    Check.new(key:, minutes:, dangerous:, options:, expected:, place:, replaces:)
  end
  def self.diagnosis(key, lesson: nil, proofs: []) = Diagnosis.new(key:, lesson_slug: lesson, proofs:)
  def self.scene(drawing: "station", level: nil, fault: nil, pumping: false, alarm: false, rain: false, live: true)
    Scene.new(drawing:, level:, fault:, pumping:, alarm:, rain:, live:)
  end
  private_class_method :check, :diagnosis, :scene

  ALL = [
    new("uroven-propal",
      passport: PASSPORT_SLUG,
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
      passport: PASSPORT_SLUG,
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
      passport: PASSPORT_SLUG,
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
      passport: PASSPORT_SLUG,
      scene: scene(drawing: "pumps", level: 0.2, fault: "wire"),
      mode: "solo",
      lesson: "programma-upravleniya-nasosom",
      deadline: 40,
      checks: [
        check("inputs", 2, place: "controller"),
        check("lt1", 5, place: "level"),
        check("output", 2, place: "controller"),
        check("coil", 5, place: "contactor"),
        check("terminal", 3, place: "strip"),
        check("button", 5, place: "button"),
        check("module", 30, place: "controller"),
        check("jumper", 1, dangerous: true, place: "strip")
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
      further_lessons: %w[uchebnaya-nasosnaya-stanciya programma-upravleniya-nasosom 07-praktika-prozvonka-cepi-po-klemmniku]),
    new("uzo-i-chaynik",
      scene: scene(drawing: "switchboard"),
      icon: "plugs-connected",
      mode: "together",
      lesson: "02-uzo-i-difavtomaty",
      deadline: 45,
      checks: [
        check("clamp", 5, place: "rcd", options: %w[zero one double], expected: "zero"),
        check("button", 1, place: "rcd"),
        check("tester", 10, place: "rcd", options: %w[ma7 ma22 ma45], expected: "ma22"),
        check("swap_rcd", 20, place: "rcd"),
        check("megger", 15, place: "cable", options: %w[low high], expected: "high"),
        check("socket", 5, place: "socket"),
        check("neutral", 10, place: "busbars"),
        check("breaker", 3, place: "rcd", dangerous: true)
      ],
      diagnoses: [
        diagnosis("kettle", lesson: "01-diagnostika-neispravnostey", proofs: %w[clamp]),
        diagnosis("weak_rcd", lesson: "02-uzo-i-difavtomaty", proofs: %w[clamp tester swap_rcd]),
        diagnosis("insulation", lesson: "01-soprotivlenie-izolyacii", proofs: %w[megger]),
        diagnosis("swapped", lesson: "01-montazh-rozetok-i-vyklyuchateley", proofs: %w[socket neutral]),
        diagnosis("bypass_neutral")
      ],
      answer: "bypass_neutral",
      evidence: %w[neutral],
      expert_route: %w[clamp neutral],
      further_lessons: %w[01-diagnostika-neispravnostey 02-sborka-kvartirnego-shchita 01-soprotivlenie-izolyacii]),
    new("treshchina-nautro",
      scene: scene(drawing: "weld"),
      icon: "magnifying-glass",
      mode: "together",
      lesson: "03-svar-predvaritelnyy-podogrev",
      deadline: 40,
      checks: [
        check("crack", 3, place: "seam", options: %w[middle toe], expected: "toe"),
        check("certificate", 5, place: "papers", options: %w[strength chemistry heat], expected: "chemistry"),
        check("preheat", 5, place: "torch"),
        check("electrodes", 5, place: "oven"),
        check("current", 3, place: "machine"),
        check("hardness", 15, place: "seam", options: %w[softer same harder], expected: "harder"),
        check("penetrant", 30, place: "seam"),
        check("cover", 10, place: "seam", dangerous: true)
      ],
      diagnoses: [
        diagnosis("overheat", lesson: "03-svar-parametry-rezhima", proofs: %w[current hardness]),
        diagnosis("damp_electrodes", lesson: "01-svar-elektrody", proofs: %w[electrodes]),
        diagnosis("hot_crack", lesson: "01-svar-defekty-iso-6520", proofs: %w[crack]),
        diagnosis("impact", proofs: %w[crack]),
        diagnosis("cold_crack")
      ],
      answer: "cold_crack",
      evidence: %w[certificate preheat],
      expert_route: %w[crack certificate preheat],
      further_lessons: %w[01-svar-klassifikaciya-staley 05-svar-ispravlenie-defektov 05-svar-defekty-rd]),
    new("razmer-upolzaet",
      scene: scene(drawing: "lathe"),
      icon: "ruler",
      mode: "together",
      lesson: "34-cnc-otk",
      deadline: 60,
      checks: [
        check("chart", 3, place: "journal", options: %w[same more back], expected: "back"),
        check("mic", 4, place: "bench"),
        check("cool", 20, place: "bench", options: %w[um0 um3 um30], expected: "um3"),
        check("insert", 5, place: "turret"),
        check("holder", 5, place: "turret"),
        check("idle", 25, place: "spindle", options: %w[zero moved], expected: "moved"),
        check("live", 1, place: "spindle", dangerous: true)
      ],
      diagnoses: [
        diagnosis("wear", lesson: "11-cnc-rejimy-rezaniya", proofs: %w[chart idle]),
        diagnosis("loose_holder", lesson: "30-cnc-naladka-chek-list", proofs: %w[holder chart idle]),
        diagnosis("gauge", lesson: "31-cnc-shtangel-mikrometr", proofs: %w[mic]),
        diagnosis("hot_part", lesson: "34-cnc-otk", proofs: %w[cool]),
        diagnosis("warmup")
      ],
      answer: "warmup",
      evidence: %w[chart idle],
      expert_route: %w[chart insert idle],
      further_lessons: %w[35-cnc-samokontrol 27-cnc-privyazka-instrument 31-cnc-shtangel-mikrometr]),
    new("poslednyaya-batareya",
      scene: scene(drawing: "heating"),
      icon: "thermometer",
      mode: "together",
      lesson: "03-sant-balansirovka",
      deadline: 60,
      checks: [
        check("first", 5, place: "radiator_first"),
        check("last", 5, place: "radiator_last"),
        check("surface", 5, place: "radiator_last"),
        check("bleed", 5, place: "air_vent", options: %w[air water], expected: "water"),
        check("valves", 10, place: "near_valves"),
        check("speed", 20, place: "boiler", options: %w[hot slightly], expected: "slightly"),
        check("close", 20, place: "near_valves", options: %w[same hot], expected: "hot"),
        check("unscrew", 2, place: "air_vent", dangerous: true)
      ],
      diagnoses: [
        diagnosis("air", lesson: "03-sant-balansirovka", proofs: %w[bleed surface close]),
        diagnosis("pump", lesson: "03-sant-balansirovka", proofs: %w[speed close]),
        diagnosis("clog", lesson: "03-sant-ispytaniya-otopleniya", proofs: %w[surface close]),
        diagnosis("shut_valve", lesson: "01-sant-montazh-radiatora", proofs: %w[valves close]),
        diagnosis("unbalanced")
      ],
      answer: "unbalanced",
      evidence: %w[close],
      expert_route: %w[first last bleed close],
      further_lessons: %w[01-sant-otoplenie-obzor 02-sant-radiatory 01-sant-montazh-radiatora]),
    new("utrom-ne-zavoditsya",
      scene: scene(drawing: "car"),
      icon: "engine",
      mode: "together",
      lesson: "01-akkumulyatornaya-batareya",
      deadline: 105,
      checks: [
        check("tester", 5, place: "battery"),
        check("running", 8, place: "engine"),
        check("starter", 45, place: "engine"),
        check("current", 30, place: "battery", options: %w[ma30 ma300 a14], expected: "a14"),
        check("fuses", 10, place: "fuses"),
        check("extrafuse", 10, place: "battery"),
        check("rem", 5, place: "trunk", options: %w[v0 v5 v12], expected: "v12"),
        check("unplug", 1, place: "battery", dangerous: true)
      ],
      diagnoses: [
        diagnosis("battery", lesson: "01-akkumulyatornaya-batareya", proofs: %w[tester]),
        diagnosis("alternator", lesson: "02-generator-i-starter", proofs: %w[running]),
        diagnosis("starter_motor", lesson: "02-generator-i-starter", proofs: %w[running starter]),
        diagnosis("module", lesson: "01-ebu-i-datchiki", proofs: %w[fuses extrafuse]),
        diagnosis("amplifier")
      ],
      answer: "amplifier",
      evidence: %w[extrafuse rem],
      expert_route: %w[tester current extrafuse rem],
      further_lessons: %w[03-multimetr-v-bortovoy-seti-praktika 02-generator-i-starter]),
    new("polosy-na-video",
      scene: scene(drawing: "interview"),
      icon: "video-camera",
      mode: "together",
      lesson: "06-fv-zatvor-i-rolling-shutter",
      deadline: 15,
      checks: [
        check("settings", 1, place: "camera"),
        check("window", 5, place: "window", options: %w[stay gone], expected: "gone"),
        check("safe", 3, place: "camera", options: %w[same half gone], expected: "gone"),
        check("fast", 2, place: "camera", options: %w[weaker same stronger], expected: "stronger"),
        check("second", 6, place: "spare"),
        check("lens", 5, place: "lens"),
        check("release", 1, place: "guest", dangerous: true)
      ],
      diagnoses: [
        diagnosis("camera", lesson: "06-fv-zatvor-i-rolling-shutter", proofs: %w[window second safe]),
        diagnosis("codec", lesson: "05b-fv-videokodeki", proofs: %w[window safe fast]),
        diagnosis("glass", lesson: "08-fv-test-obektiva", proofs: %w[lens window safe]),
        diagnosis("pwm", lesson: "06-fv-zatvor-i-rolling-shutter", proofs: %w[safe]),
        diagnosis("shutter")
      ],
      answer: "shutter",
      evidence: %w[safe],
      expert_route: %w[window settings safe],
      further_lessons: %w[06-fv-zatvor-i-rolling-shutter 02-fv-pravilo-180-i-nd]),
    new("robot-padaet",
      scene: scene(drawing: "humanoid"),
      icon: "cpu",
      mode: "together",
      lesson: "robo-zhurnal-i-diagnostika",
      deadline: 45,
      checks: [
        check("rest", 2, place: "battery"),
        check("log", 5, place: "laptop", options: %w[flat small deep], expected: "deep"),
        check("morning", 10, place: "spare", options: %w[falls walks], expected: "walks"),
        check("rollback", 20, place: "laptop"),
        check("imu", 10, place: "imu"),
        check("knee", 15, place: "knee"),
        check("cutoff", 2, place: "laptop", dangerous: true)
      ],
      diagnoses: [
        diagnosis("program", lesson: "robo-gumanoid-stoit-praktika", proofs: %w[morning rollback]),
        diagnosis("charge", proofs: %w[rest]),
        diagnosis("imu_fault", lesson: "robo-datchiki-enkoder-imu-sila", proofs: %w[imu morning]),
        diagnosis("knee_drive", lesson: "robo-privod-iznutri", proofs: %w[knee morning]),
        diagnosis("sag")
      ],
      answer: "sag",
      evidence: %w[log morning],
      expert_route: %w[rest log morning],
      further_lessons: %w[robo-litievaya-batareya robo-nayti-neispravnost-praktika])
  ].freeze

  def self.all = ALL
  def self.find(slug) = ALL.find { it.slug == slug }
  def self.for_lesson(lesson_slug) = ALL.select { it.lesson_slug == lesson_slug }

  def self.by_profession
    Path.in_catalog.localized.order(:position).filter_map do |path|
      incidents = for_path(path)
      [ path, incidents ] if incidents.any?
    end
  end

  def self.for_path(path)
    lesson_slugs = path.lessons.publicly_visible.where(slug: ALL.map(&:lesson_slug)).pluck(:slug)
    ALL.select { lesson_slugs.include?(it.lesson_slug) }
  end

  def to_param = slug
  def places = checks.filter_map(&:place).uniq
  def place_name(place) = t?("places.#{place}") ? t("places.#{place}") : I18n.t("incidents.places.#{place}")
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
    slugs = diagnoses.filter_map(&:lesson_slug) + further_lesson_slugs + [ passport_slug ].compact
    Lesson.where(slug: slugs).includes(:course, :path).select(&:publicly_visible?).index_by(&:slug)
  end
end

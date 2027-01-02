// @ts-check
import CalculatorController from "controllers/calculator_controller"
import { solarDay, HORIZON, GOLDEN_TOP, GOLDEN_BOTTOM, BLUE_BOTTOM } from "calculators/math/sun"

const LAP = 14000
const HOLD = 2000
const SCENE_TOP = 14
const SCENE_BOTTOM = -8
const HORIZON_Y = 180
const DEGREE = 8
const SUN_FROM = 262
const SUN_TO = 404
const SHADOW_UNIT = 100
const SHADOW_LIMIT = 170
const SHADOW_GROWTH = 40
const COMPASS_RADIUS = 70
const RAD = Math.PI / 180

const clamp = (value, min = 0, max = 1) => Math.max(min, Math.min(max, value))
const ramp = (value, from, to) => clamp((value - from) / (to - from))

export default class extends CalculatorController {
  // Lifecycle

  connect() {
    this.figure = this.element.querySelector(".golden")
    this.messages = JSON.parse(this.figure.dataset.messages)
    this.progress = 0
    this.playing = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    super.connect()
    this.playing ? this.#play() : this.#rest()
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
  }

  // Actions

  locate() {
    if (!navigator.geolocation) return this.#fail()

    this.element.dataset.locating = "true"
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => {
        this.#fill("lat", coords.latitude.toFixed(4))
        this.#fill("lon", coords.longitude.toFixed(4))
        this.#fill("tz", String(-new Date().getTimezoneOffset() / 60))
        delete this.element.dataset.locating
        this.compute()
      },
      () => this.#fail()
    )
  }

  city({ target }) {
    const { lat, lon, tz } = target.selectedOptions[0].dataset
    if (!lat) return
    this.#fill("lat", lat)
    this.#fill("lon", lon)
    this.#fill("tz", tz)
  }

  toggle() {
    if (this.playing) return this.#pause()
    if (this.progress >= 1) this.progress = 0
    this.playing = true
    this.#play()
  }

  scrub(event) {
    event.stopPropagation()
    this.#pause()
    this.progress = Number(event.target.value) / 1000
    this.#draw()
  }

  turn(event) {
    event.stopPropagation()
    this.progress = 0
    this.#chart()
    this.playing ? this.#play() : this.#rest()
  }

  paint(input) {
    this.day = this.#solve(input)
    this.#followCity(input)
    this.render(this.#report(this.day))
    this.figure.dataset.state = this.day ? "ready" : "empty"
    this.#chart()
    this.#draw()
  }

  // Private

  #solve({ lat, lon, tz, month, day }) {
    if (lat == null || Math.abs(lat) > 90) return null
    return solarDay({
      lat: clamp(lat, -89.9, 89.9),
      lon: lon ?? 0,
      tz: tz ?? 0,
      month: clamp(parseInt(month, 10) || 6, 1, 12),
      day: clamp(Math.round(day ?? 21), 1, 31)
    })
  }

  #report(sun) {
    const keys = [ "sunrise", "sunset", "azrise", "azset", "golden", "goldenMorning", "blue", "blueMorning", "length", "hmax" ]
    const out = Object.fromEntries(keys.map((key) => [ key, "—" ]))
    if (!sun) return out

    const golden = sun.band(GOLDEN_TOP, GOLDEN_BOTTOM)
    const blue = sun.band(GOLDEN_BOTTOM, BLUE_BOTTOM)
    out.hmax = this.num(sun.noonAltitude, 1)
    out.golden = this.#window(sun, golden, 1)
    out.goldenMorning = this.#window(sun, golden, -1)
    out.blue = this.#window(sun, blue, 1)
    out.blueMorning = this.#window(sun, blue, -1)
    if (golden) out.length = this.#duration((golden.to - golden.from) * (golden.from === 0 ? 2 : 1))

    const half = sun.hoursFromNoon(HORIZON)
    if (half > 0 && half < 12) {
      out.sunrise = this.hhmm(sun.noon - half)
      out.sunset = this.hhmm(sun.noon + half)
      out.azrise = this.num(sun.azimuth(sun.noon - half), 0)
      out.azset = this.num(sun.azimuth(sun.noon + half), 0)
    }
    return out
  }

  #window(sun, band, side) {
    if (!band) return "—"
    const { from, to } = band
    const clock = (hours) => this.hhmm(sun.noon + side * hours)
    if (from === 0 && to === 12) return this.messages.around_clock
    if (from === 0) return `${this.hhmm(sun.noon - to)} — ${this.hhmm(sun.noon + to)}`
    if (to === 12) return (side > 0 ? this.messages.from_time : this.messages.until_time).replace("__", clock(from))
    return side > 0 ? `${clock(from)} — ${clock(to)}` : `${clock(to)} — ${clock(from)}`
  }

  #duration(hours) {
    const minutes = Math.round(hours * 60)
    const rest = `${minutes % 60} ${this.messages.minutes}`
    return minutes < 60 ? rest : `${Math.floor(minutes / 60)} ${this.messages.hours} ${rest}`
  }

  get #morning() {
    return this.figure.querySelector("input[value='morning']").checked
  }

  #span() {
    const high = this.day.hoursFromNoon(SCENE_TOP)
    const low = Math.max(this.day.hoursFromNoon(SCENE_BOTTOM), high + 0.5)
    const noon = this.day.noon
    return this.#morning ? [ noon - low, noon - high ] : [ noon + high, noon + low ]
  }

  #clockAt(progress) {
    const [ start, end ] = this.#span()
    return start + (end - start) * progress
  }

  #sunPoint(progress) {
    const along = this.#morning ? 1 - progress : progress
    return [
      SUN_FROM + (SUN_TO - SUN_FROM) * along,
      HORIZON_Y - this.day.altitude(this.#clockAt(progress)) * DEGREE
    ]
  }

  #chart() {
    if (!this.day) return
    const points = Array.from({ length: 41 }, (_, i) => this.#sunPoint(i / 40).map((n) => n.toFixed(1)).join(" "))
    this.#part("path").setAttribute("d", `M${points.join("L")}`)

    const half = this.day.hoursFromNoon(HORIZON)
    const risesAndSets = half > 0 && half < 12
    for (const [ name, side ] of [ [ "rise", -1 ], [ "set", 1 ] ]) {
      const ray = this.#part(name)
      ray.style.display = risesAndSets ? "" : "none"
      if (risesAndSets) ray.style.transform = `rotate(${this.day.azimuth(this.day.noon + side * half)}deg)`
    }
    this.#paintTrack()
  }

  #paintTrack() {
    const stops = []
    for (let i = 0; i <= 60; i++) {
      const tone = this.#tone(this.day.altitude(this.#clockAt(i / 60)))
      stops.push(`var(--golden-track-${tone}) ${(i / 60 * 100).toFixed(1)}%`)
    }
    this.figure.style.setProperty("--golden-track", `linear-gradient(90deg, ${stops.join(", ")})`)
  }

  #tone(altitude) {
    if (altitude > GOLDEN_TOP) return "day"
    if (altitude > GOLDEN_BOTTOM) return "golden"
    return altitude > BLUE_BOTTOM ? "blue" : "night"
  }

  #draw() {
    if (!this.day) return
    const clock = this.#clockAt(this.progress)
    const altitude = this.day.altitude(clock)
    const azimuth = this.day.azimuth(clock)
    const [ x, y ] = this.#sunPoint(this.progress)
    const tone = this.#tone(altitude)

    const style = this.figure.style
    style.setProperty("--warm", String(ramp(altitude, 16, 3) * ramp(altitude, -6, -2)))
    style.setProperty("--dusk", String(ramp(altitude, 1, -4.5)))
    style.setProperty("--dark", String(ramp(altitude, -5, -8)))
    style.setProperty("--cast", String(ramp(altitude, 0, 4)))
    style.setProperty("--beam", String(ramp(altitude, -1, 1)))

    this.#all("sun").forEach((el) => el.style.transform = `translate(${x}px, ${y}px)`)
    this.#part("ghost").style.display = altitude < HORIZON ? "" : "none"
    this.#part("pointer").style.transform = `translateY(${clamp(HORIZON_Y - altitude * DEGREE, 40, 232)}px)`

    const ratio = altitude > 0 ? 1 / Math.tan(altitude * RAD) : Infinity
    const length = Math.min(SHADOW_LIMIT, SHADOW_GROWTH * Math.sqrt(ratio))
    this.#all("shadow").forEach((el) => el.style.transform = `scaleX(${length / SHADOW_UNIT})`)
    this.#part("needle").style.transform = `rotate(${azimuth}deg)`

    this.figure.dataset.tone = tone
    this.#text("clock", this.hhmm(clock))
    this.#text("altitude", `${altitude > 0 ? "+" : ""}${this.num(altitude, 1)}°`)
    this.#text("azimuth", `${this.num(azimuth, 0)}°`)
    this.#text("shadow", this.#shadowWords(altitude, ratio))
    this.#text("phase", this.messages[`phase_${tone === "golden" && altitude < 0 ? "afterglow" : tone}`])
    this.figure.querySelector("[data-scrub]").value = String(Math.round(this.progress * 1000))
  }

  #shadowWords(altitude, ratio) {
    if (altitude <= 0.5) return this.messages.no_shadow
    if (ratio > 30) return this.messages.shadow_endless
    return `× ${this.num(ratio, 1)}`
  }

  #play() {
    cancelAnimationFrame(this.frame)
    this.figure.dataset.playing = "true"
    let last
    const step = (now) => {
      const elapsed = Math.min(now - (last ?? now), 100)
      last = now
      this.progress += elapsed / LAP
      if (this.progress > 1 + HOLD / LAP) this.progress = 0
      const shown = this.progress
      this.progress = Math.min(shown, 1)
      this.#draw()
      this.progress = shown
      this.frame = requestAnimationFrame(step)
    }
    this.frame = requestAnimationFrame(step)
  }

  #pause() {
    cancelAnimationFrame(this.frame)
    this.playing = false
    this.progress = Math.min(this.progress, 1)
    this.figure.dataset.playing = "false"
  }

  #rest() {
    this.figure.dataset.playing = "false"
    if (!this.day) return
    const steps = Array.from({ length: 101 }, (_, i) => i / 100)
    const miss = (progress) => Math.abs(this.day.altitude(this.#clockAt(progress)) - 3)
    this.progress = steps.reduce((best, progress) => miss(progress) < miss(best) ? progress : best)
    this.#draw()
  }

  #followCity({ lat, lon, tz }) {
    const select = this.element.querySelector("[data-city]")
    const match = [ ...select.options ].find(({ dataset }) =>
      Number(dataset.lat) === lat && Number(dataset.lon) === lon && Number(dataset.tz) === tz)
    select.value = match ? match.value : ""
  }

  #part(name) {
    return this.figure.querySelector(`[data-part="${name}"]`)
  }

  #all(name) {
    return this.figure.querySelectorAll(`[data-part="${name}"]`)
  }

  #text(name, value) {
    const slot = this.figure.querySelector(`[data-live="${name}"]`)
    if (slot.textContent !== value) slot.textContent = value
  }

  #fail() {
    this.element.dataset.locating = "failed"
  }

  #fill(field, value) {
    const input = this.element.querySelector(`[data-field="${field}"]`)
    if (input) input.value = value
  }
}

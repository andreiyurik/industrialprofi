// @ts-check
import CalculatorController from "controllers/calculator_controller"
import { ohmsLaw } from "calculators/math/electrical"

const QUANTITIES = ["u", "i", "r", "p"]
const SLIDE_DEFAULTS = { u: 12, r: 4 }
const clamp = (value, low, high) => Math.min(high, Math.max(low, value))
// Величины гуляют от мА до кВт, поэтому скорость и нагрев идут по декадам.
const decades = (value, from, span) => clamp((Math.log10(Math.abs(value)) - from) / span, 0, 1)

export default class extends CalculatorController {
  disconnect() {
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  // A drag fires faster than the screen refreshes: one repaint per frame, with the latest values.
  compute(event) {
    if (!event?.target?.dataset?.slide) return super.compute(event)

    this.frame ||= requestAnimationFrame(() => {
      this.frame = null
      super.compute(event)
    })
  }

  // A slider makes U and R the given pair, or a third value would contradict the other two.
  slide({ target }) {
    const name = target.dataset.slide
    const other = name === "u" ? "r" : "u"
    this.#field(name).value = String(Number((10 ** Number(target.value)).toPrecision(2)))
    if (!this.#field(other).value.trim()) {
      const known = this.solved?.[other]
      this.#field(other).value = String(Number((Number.isFinite(known) && known > 0 ? known : SLIDE_DEFAULTS[other]).toPrecision(3)))
    }
    this.#field("i").value = this.#field("p").value = ""
    this.sliding = target
    this.#parts.diagram.toggleAttribute("data-sliding", true)
  }

  settle() {
    this.#parts.diagram.removeAttribute("data-sliding")
  }

  preset({ currentTarget }) {
    QUANTITIES.forEach((key) => { this.#field(key).value = currentTarget.dataset[key] ?? "" })
    this.compute({ target: currentTarget })
  }

  paint(input) {
    const solved = this.solved = ohmsLaw(input)

    this.render(Object.fromEntries(QUANTITIES.map((key) => [key, this.num(solved[key], 3)])))
    if (this.#parts.diagram) this.#draw(input, solved)
  }

  // Private

  get #parts() {
    const diagram = this.element.querySelector("[data-diagram]")
    return this.parts ||= diagram ? {
      diagram,
      chips: Object.fromEntries(QUANTITIES.map((key) => [key, diagram.querySelector(`[data-quantity="${key}"]`)])),
      dots: diagram.querySelector("[data-dots]"),
      say: diagram.querySelector("[data-say]"),
      ranges: [...diagram.querySelectorAll("[data-slide]")],
      phrases: JSON.parse(diagram.dataset.phrases)
    } : {}
  }

  #field(name) {
    return this.fields?.[name] || ((this.fields ||= {})[name] = this.element.querySelector(`[data-field="${name}"]`))
  }

  #draw(input, solved) {
    const { diagram, chips } = this.#parts
    const texts = Object.fromEntries(QUANTITIES.map((key) => [key, this.sig(solved[key])]))

    QUANTITIES.forEach((key) => {
      chips[key].dataset.state = input[key] != null ? "given" : solved[key] == null ? "empty" : "derived"
      chips[key].toggleAttribute("data-long", texts[key].length > 5)
    })
    this.label(texts)

    const state = this.#state(solved)
    diagram.dataset.state = state
    diagram.style.setProperty("--ohm-push", String(solved.u == null ? 0.2 : 0.2 + 0.8 * decades(solved.u, -1, 3.4)))
    diagram.style.setProperty("--ohm-squeeze", String(solved.r == null ? 0.6 : 0.3 + 0.7 * decades(solved.r, -1, 5)))
    diagram.style.setProperty("--ohm-heat", state === "flow" ? String(0.15 + 0.85 * decades(solved.p, -2, 5)) : "0")
    this.#flow(state === "short" ? 1 : state === "flow" ? decades(solved.i, -3, 5) : 0)
    this.#say(state, texts)
    this.#followSliders(solved, texts)
  }

  #state({ u, i, r, p }) {
    if (r === 0) return "short"
    if ([u, i, r, p].some((value) => value == null)) return "empty"
    return i === 0 ? "still" : "flow"
  }

  // playbackRate, not animation-duration: changing the duration makes the dots jump.
  #flow(share) {
    const { dots } = this.#parts
    dots.style.strokeWidth = `${3 + share * 3}px`
    dots.getAnimations().forEach((animation) => {
      if (animation instanceof CSSAnimation) animation.playbackRate = 0.3 + share * 2.7
    })
  }

  #say(state, texts) {
    const { say, phrases } = this.#parts
    const text = phrases[state].replace(/%\{(\w+)\}/g, (_, name) => texts[name])
    if (say.textContent !== text) say.textContent = text
  }

  // The slider in the hand keeps its own position: snapping it to the rounded value makes it stutter.
  #followSliders(solved, texts) {
    this.#parts.ranges.forEach((range) => {
      const name = range.dataset.slide
      const value = solved[name]
      if (range !== this.sliding && value > 0) range.value = String(Math.log10(value))
      const text = `${texts[name]} ${range.dataset.unit}`
      range.setAttribute("aria-valuetext", text)
      range.nextElementSibling.textContent = text
    })
    this.sliding = null
  }
}

// @ts-check
import CalculatorController from "controllers/calculator_controller"
import { voltageDrop, DROP_LIMIT_PERCENT } from "calculators/math/electrical"

// Заполнение краснеет ровно там, где линия перестаёт укладываться в норму.
const SCALE_MAX_PERCENT = 10

const PHASE_VOLTS = { 1: 220, 3: 380 }

export default class extends CalculatorController {
  // Switching the network swaps its standard voltage; a voltage typed by hand stays.
  compute(event) {
    if (event?.target?.dataset?.field === "phase") {
      const volts = this.element.querySelector('[data-field="u"]')
      const standard = Object.values(PHASE_VOLTS).map(String)
      if (volts && standard.includes(volts.value.trim())) volts.value = String(PHASE_VOLTS[event.target.value])
    }
    super.compute(event)
  }

  paint(input) {
    const result = voltageDrop(input)

    this.render({
      du: this.num(result.drop, 2),
      dupct: { text: this.num(result.percent, 2), status: this.#status(result) },
      verdict: result.withinLimit == null ? null : this.#status(result)
    })
    this.#draw(input, result)
  }

  // Private

  #status(result) {
    if (result.withinLimit == null) return ""
    return result.withinLimit ? "ok" : "warn"
  }

  #draw(input, result) {
    const diagram = this.element.querySelector("[data-diagram]")
    if (!diagram) return

    diagram.dataset.state = result.percent == null ? "empty" : this.#status(result)

    // scaleX, не ширина: transform анимируется CSS-ом везде, геометрия SVG — не везде.
    const fill = diagram.querySelector("[data-drop-fill]")
    if (fill) {
      const share = Math.min(1, Math.max(0, (result.percent ?? 0) / SCALE_MAX_PERCENT))
      fill.style.transform = `scaleX(${share})`
    }

    this.label({
      limit: `${this.num(DROP_LIMIT_PERCENT, 0)} %`,
      source: input.u == null ? this.num(null) : `${this.num(input.u, 0)} В`,
      load: result.remaining == null ? this.num(null) : `${this.num(result.remaining, 1)} В`,
      length: input.l == null ? this.num(null) : `${this.num(input.l, 0)} м`,
      drop: result.percent == null ? this.num(null) : `−${this.num(result.percent, 1)} %`
    })
  }
}

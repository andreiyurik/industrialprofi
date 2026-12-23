import { Controller } from "@hotwired/stimulus"
import { rafThrottle } from "helpers/timing_helpers"

const COMPACT = "(max-width: 1023px)"

// Hides past its own height. Wide screens show it again at the top of the page; compact ones
// on any scroll up, because the menu button is the only navigation there.
export default class extends Controller {
  static classes = ["hidden"]

  connect() {
    this.lastY = 0
    this.onScroll = rafThrottle(() => this.update())
    window.addEventListener("scroll", this.onScroll, { passive: true })
    this.update() // set the right state if the page loads already scrolled
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    this.onScroll.cancel()
  }

  update() {
    const threshold = this.element.offsetHeight || 64
    const y = Math.max(window.scrollY, 0)
    const returning = window.matchMedia(COMPACT).matches && y < this.lastY
    if (y !== this.lastY || y <= threshold) {
      this.element.classList.toggle(this.hiddenClass, y > threshold && !returning)
    }
    this.lastY = y
  }
}

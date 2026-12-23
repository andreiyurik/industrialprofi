import { Controller } from "@hotwired/stimulus"

const DOCKED = "(min-width: 1280px)"

// Lives on the lesson layout wrapper so the open state survives Turbo Stream
// replacements of the panel itself.
export default class extends Controller {
  static targets = ["panel", "toggle", "close"]
  static classes = ["open", "collapsed"]

  // Turbo restores the page as it was left; the cookie holds the reader's latest choice.
  connect() {
    this.element.classList.remove(this.openClass)
    this.element.classList.toggle(this.collapsedClass, document.cookie.includes("lesson_sidebar=collapsed"))
    this.#announce()
  }

  // Runs on load and every Turbo Stream swap; keeps the current lesson centered
  // without touching the page scroll position.
  panelTargetConnected(panel) {
    const current = panel.querySelector('[aria-current="page"]')
    if (!current) return

    const delta = current.getBoundingClientRect().top - panel.getBoundingClientRect().top
    panel.scrollTop += delta - panel.clientHeight / 2
  }

  toggle() {
    if (this.#docked) {
      this.#remember(this.element.classList.toggle(this.collapsedClass))
    } else {
      this.element.classList.add(this.openClass)
      this.closeTarget.focus({ preventScroll: true })
    }
    this.#announce()
  }

  close() {
    if (!this.element.classList.contains(this.openClass)) return

    this.element.classList.remove(this.openClass)
    this.toggleTargets.find((toggle) => toggle.offsetParent).focus({ preventScroll: true })
    this.#announce()
  }

  #remember(collapsed) {
    document.cookie = collapsed
      ? "lesson_sidebar=collapsed; path=/; max-age=31536000; samesite=lax"
      : "lesson_sidebar=; path=/; max-age=0; samesite=lax"
  }

  #announce() {
    const { classList } = this.element
    const shown = this.#docked ? !classList.contains(this.collapsedClass) : classList.contains(this.openClass)
    this.toggleTargets.forEach((toggle) => toggle.setAttribute("aria-expanded", shown))
  }

  get #docked() {
    return window.matchMedia(DOCKED).matches
  }
}

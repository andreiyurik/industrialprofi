import { Controller } from "@hotwired/stimulus"

const DOCKED = "(min-width: 1280px)"

// Lives on the lesson layout wrapper so the open state survives Turbo Stream
// replacements of the panel itself.
export default class extends Controller {
  static targets = ["panel", "opener", "collapser"]
  static classes = ["open", "collapsed"]

  // Turbo restores the page as it was left; the cookie holds the reader's latest choice.
  connect() {
    this.#render(document.cookie.includes("lesson_sidebar=collapsed"))
  }

  // Runs on load and every Turbo Stream swap; keeps the current lesson centered
  // without touching the page scroll position.
  panelTargetConnected(panel) {
    this.#centerCurrentLesson(panel)
  }

  open() {
    if (window.matchMedia(DOCKED).matches) {
      this.#expand()
    } else {
      this.element.classList.add(this.openClass)
    }
  }

  close() {
    this.element.classList.remove(this.openClass)
  }

  collapse() {
    document.cookie = "lesson_sidebar=collapsed; path=/; max-age=31536000; samesite=lax"
    this.#render(true)
    this.openerTarget.focus({ preventScroll: true })
  }

  #expand() {
    document.cookie = "lesson_sidebar=; path=/; max-age=0; samesite=lax"
    this.#render(false)
    this.#centerCurrentLesson(this.panelTarget)
    this.collapserTarget.focus({ preventScroll: true })
  }

  #render(collapsed) {
    this.element.classList.toggle(this.collapsedClass, collapsed)
  }

  #centerCurrentLesson(panel) {
    const current = panel.querySelector('[aria-current="page"]')
    if (!current) return

    const delta = current.getBoundingClientRect().top - panel.getBoundingClientRect().top
    panel.scrollTop += delta - panel.clientHeight / 2
  }
}

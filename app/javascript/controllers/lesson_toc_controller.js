import { Controller } from "@hotwired/stimulus"
import { rafThrottle } from "helpers/timing_helpers"

const READING_LINE = 96

export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.anchored = new Map() // anchor element -> its TOC link, document order

    this.linkTargets.forEach((link) => {
      const anchor = this.anchorFor(link)
      if (anchor) this.anchored.set(anchor, link)
    })

    this.onScroll = rafThrottle(() => this.update())
    window.addEventListener("scroll", this.onScroll, { passive: true })

    this.update()
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    this.onScroll.cancel()
    clearTimeout(this.settleTimer)
  }

  // data-action="lesson-toc#jump" on every TOC link.
  jump(event) {
    const link = event.currentTarget
    const anchor = this.anchorFor(link)
    if (!anchor) return // let the browser handle a dead link

    event.preventDefault()
    this.mark(link)

    // Holds the highlight on the clicked entry while the page glides past sections in between.
    this.settling = true
    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(() => {
      this.settling = false
      this.update()
    }, 700)

    const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    anchor.scrollIntoView({ behavior: reduceMotion ? "auto" : "smooth" })
    history.replaceState(history.state, "", link.getAttribute("href"))
  }

  update() {
    if (this.settling) return

    const entries = [...this.anchored.entries()]
    if (entries.length === 0) return

    // At the very bottom the last sections can never reach the reading line.
    const atBottom =
      window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 2
    if (atBottom) {
      this.mark(entries.at(-1)[1])
      return
    }

    let current = entries[0][1]
    for (const [anchor, link] of entries) {
      if (anchor.getBoundingClientRect().top <= READING_LINE) current = link
    }
    this.mark(current)
  }

  mark(current) {
    this.linkTargets.forEach((link) => {
      if (link === current) {
        link.setAttribute("aria-current", "true")
      } else {
        link.removeAttribute("aria-current")
      }
    })
    this.reveal(current)
  }

  reveal(link) {
    if (link === this.linkTargets[0]) {
      this.element.scrollTop = 0
      return
    }

    const rail = this.element.getBoundingClientRect()
    const entry = link.getBoundingClientRect()

    if (entry.top < rail.top) {
      this.element.scrollTop -= rail.top - entry.top
    } else if (entry.bottom > rail.bottom) {
      this.element.scrollTop += entry.bottom - rail.bottom
    }
  }

  anchorFor(link) {
    return document.getElementById(decodeURIComponent(link.getAttribute("href")).slice(1))
  }
}

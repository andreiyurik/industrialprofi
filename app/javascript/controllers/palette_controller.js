import { Controller } from "@hotwired/stimulus"

// Ctrl/Cmd+K or "/" opens a native <dialog> with live search; the trigger stays a
// real link to /search, so without JS it falls back to the full page.
export default class extends Controller {
  static targets = ["dialog", "input"]

  open() {
    this.dialogTarget.showModal()
    this.inputTarget.select()
  }

  close() {
    this.dialogTarget.close()
  }

  backdropClose(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  hotkey(event) {
    if (this.#commandK(event)) {
      event.preventDefault()
      this.dialogTarget.open ? this.close() : this.open()
    } else if (event.key === "/" && !this.#typing(event)) {
      event.preventDefault()
      this.open()
    }
  }

  // Enter opens the first answer; the arrows walk the list, wrapping past its ends.
  navigate(event) {
    const links = [ ...this.dialogTarget.querySelectorAll("#palette_results a") ]
    const at = links.indexOf(document.activeElement)
    if (event.key === "Enter") {
      if (at >= 0 || !this.inputTarget.value.trim()) return
      event.preventDefault()
      this.#openFirst()
    } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      if (!links.length) return
      event.preventDefault()
      const step = event.key === "ArrowDown" ? 1 : -1
      const next = at < 0 && step < 0 ? links.length - 1 : at + step
      next < 0 || next >= links.length ? this.inputTarget.focus() : links[next].focus()
    }
  }

  // Private

  // The list trails the typing, so wait for the answer to what is in the field now.
  #openFirst() {
    const typed = this.inputTarget.value.trim()
    const frame = this.dialogTarget.querySelector("#palette_results")
    const ready = () => frame.querySelector("[data-query]")?.dataset.query === typed
    const open = () => {
      if (!ready()) return
      frame.removeEventListener("turbo:frame-load", open)
      frame.querySelector(".palette-result")?.click()
    }
    if (ready()) return open()

    frame.addEventListener("turbo:frame-load", open)
    this.inputTarget.form.requestSubmit()
  }

  // "л" sits on the K key in ЙЦУКЕН, so the shortcut survives the RU layout.
  #commandK(event) {
    return (event.metaKey || event.ctrlKey) && ["k", "K", "л", "Л"].includes(event.key)
  }

  #typing(event) {
    return event.target.closest?.("input, textarea, select, [contenteditable]")
  }
}

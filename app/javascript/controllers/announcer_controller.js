import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["status", "message"]

  messageTargetConnected(element) {
    this.statusTarget.textContent = element.textContent.replace(/\s+/g, " ").trim()
  }
}

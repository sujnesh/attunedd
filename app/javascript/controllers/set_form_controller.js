import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["weight"]

  connect() {
    // Auto-focus weight input when form mounts
    if (this.hasWeightTarget) {
      this.weightTarget.focus()
    }
  }
}

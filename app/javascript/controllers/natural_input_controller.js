import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "results"]
  static values = { parseUrl: String }

  submit() {
    const rawInput = this.inputTarget.value.trim()
    if (!rawInput) return

    const token = document.querySelector('meta[name="csrf-token"]')?.content
    const body = new URLSearchParams({ raw_input: rawInput })

    fetch(this.parseUrlValue, {
      method: "POST",
      headers: {
        "Accept": "text/vnd.turbo-stream.html",
        "X-CSRF-Token": token
      },
      body: body
    })
      .then(response => response.text())
      .then(html => {
        Turbo.renderStreamMessage(html)
      })

    this.inputTarget.value = ""
  }
}

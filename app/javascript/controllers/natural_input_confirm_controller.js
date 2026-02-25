import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { sets: Array, url: String }

  async confirm() {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    const sets = this.setsValue

    for (const set of sets) {
      const body = new URLSearchParams({
        exercise_name: set.exercise_name || "",
        weight: set.weight || "",
        reps: set.reps,
        rpe: set.rpe || 7.0,
        set_number: set.set_number
      })

      await fetch(this.urlValue, {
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
    }

    // Clear the results area after confirming
    const results = document.getElementById("natural_input_results")
    if (results) results.innerHTML = ""
  }

  cancel() {
    const results = document.getElementById("natural_input_results")
    if (results) results.innerHTML = ""
  }
}

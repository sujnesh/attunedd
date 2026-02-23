import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "results", "form", "exerciseName", "selectedLabel", "customForm", "customName"]
  static values = { exercises: Array, createUrl: String, filter: String }

  connect() {
    if (this.filterValue) {
      this.inputTarget.placeholder = `Search ${this.filterValue.replace("_", " ")} exercises...`
    }
  }

  search() {
    const query = this.inputTarget.value.trim().toLowerCase()

    if (query.length < 2) {
      this.resultsTarget.classList.add("hidden")
      return
    }

    let matches = this.exercisesValue.filter(ex => ex.name.toLowerCase().includes(query))

    // Apply muscle filter if set
    if (this.filterValue) {
      const filtered = matches.filter(ex => ex.primary_muscle === this.filterValue)
      if (filtered.length > 0) matches = filtered
    }

    matches = matches.slice(0, 10)

    if (matches.length === 0) {
      // Show "Create Custom Exercise" option
      const name = this.inputTarget.value.trim()
      this.resultsTarget.innerHTML = `
        <button type="button"
                class="block w-full px-4 py-3 text-left text-[13px] text-teal-300 hover:bg-neutral-800 transition"
                data-action="click->exercise-search#showCustomForm"
                data-name="${this.escapeHtml(name)}">
          + Create "<span class="font-semibold">${this.escapeHtml(name)}</span>" as custom exercise
        </button>`
      this.resultsTarget.classList.remove("hidden")
      return
    }

    this.resultsTarget.innerHTML = matches
      .map(ex => {
        const muscle = ex.primary_muscle ? ex.primary_muscle.replace("_", " ") : ""
        const equip = ex.equipment_type || ""
        return `<button type="button"
                  class="flex w-full items-center justify-between px-4 py-2 text-left text-[13px] text-white hover:bg-neutral-800 transition"
                  data-action="click->exercise-search#select"
                  data-name="${this.escapeHtml(ex.name)}">
            <span>${this.escapeHtml(ex.name)}</span>
            <span class="flex items-center gap-1.5">
              ${muscle ? `<span class="rounded-full px-1.5 py-0.5 text-[10px] font-semibold bg-neutral-700/80 text-neutral-400">${this.escapeHtml(muscle)}</span>` : ""}
              ${equip ? `<span class="text-[10px] text-neutral-600">${this.escapeHtml(equip)}</span>` : ""}
            </span>
          </button>`
      })
      .join("")

    this.resultsTarget.classList.remove("hidden")
  }

  select(event) {
    const name = event.currentTarget.dataset.name

    this.exerciseNameTarget.value = name
    this.selectedLabelTarget.textContent = name
    this.inputTarget.value = ""
    this.resultsTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    if (this.hasCustomFormTarget) this.customFormTarget.classList.add("hidden")
  }

  showCustomForm(event) {
    const name = event.currentTarget.dataset.name

    this.resultsTarget.classList.add("hidden")
    this.formTarget.classList.add("hidden")
    if (this.hasCustomFormTarget) {
      this.customNameTarget.value = name
      this.customFormTarget.classList.remove("hidden")
    }
  }

  customCreated(event) {
    if (!event.detail.success) return

    // Auto-select the newly created exercise
    const name = this.customNameTarget.value
    this.exerciseNameTarget.value = name
    this.selectedLabelTarget.textContent = name
    this.inputTarget.value = ""
    if (this.hasCustomFormTarget) this.customFormTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }
}

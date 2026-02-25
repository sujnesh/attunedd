import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "preview", "previewText"]
  static values = { url: String }

  connect() {
    this.timeout = null
  }

  disconnect() {
    clearTimeout(this.timeout)
  }

  interpret() {
    clearTimeout(this.timeout)

    const rawText = this.inputTarget.value.trim()
    if (!rawText) {
      this.hidePreview()
      return
    }

    this.timeout = setTimeout(() => this.fetchInterpretation(rawText), 300)
  }

  clear() {
    clearTimeout(this.timeout)
    this.hidePreview()
  }

  async fetchInterpretation(rawText) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          "Accept": "application/json",
          "X-CSRF-Token": token
        },
        body: new URLSearchParams({ raw_text: rawText })
      })

      if (!response.ok) return

      const data = await response.json()
      this.updatePreview(data)
    } catch {
      // Silently ignore network errors for live preview
    }
  }

  updatePreview(data) {
    if (data.status === "empty" || !data.preview) {
      this.hidePreview()
      return
    }

    this.previewTextTarget.textContent = data.preview
    this.previewTarget.className = this.previewClasses(data.status)
    this.previewTarget.classList.remove("hidden")
  }

  hidePreview() {
    if (this.hasPreviewTarget) {
      this.previewTarget.classList.add("hidden")
    }
  }

  previewClasses(status) {
    const base = "mt-2 rounded-xl px-3 py-2 text-sm transition-colors"

    switch (status) {
      case "high_confidence":
        return `${base} border border-green-700/40 bg-green-950/40 text-green-300`
      case "medium_confidence":
        return `${base} border border-yellow-700/40 bg-yellow-950/40 text-yellow-300`
      case "low_confidence":
        return `${base} border border-orange-700/40 bg-orange-950/40 text-orange-300`
      case "unrecognized":
        return `${base} border border-red-700/40 bg-red-950/40 text-red-300`
      default:
        return `${base} border border-neutral-700/40 bg-neutral-950/40 text-neutral-300`
    }
  }
}

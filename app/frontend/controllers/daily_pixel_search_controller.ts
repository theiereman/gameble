import { Controller } from "@hotwired/stimulus"
import { clearsOnEscape, Debounce, summaryOf } from "../lib/set_search"

export default class extends Controller<HTMLElement> {
  static targets = ["form", "field", "status", "suggestion"]
  static values = { frame: String }

  declare readonly formTarget: HTMLFormElement
  declare readonly fieldTarget: HTMLInputElement
  declare readonly statusTarget: HTMLElement
  declare readonly suggestionTargets: HTMLElement[]
  declare readonly frameValue: string

  private readonly debounce = new Debounce()

  disconnect(): void {
    this.debounce.cancel()
  }

  typed(event: Event): void {
    if (event.target !== this.fieldTarget) return
    // A composition (IME) is not text yet: wait for compositionend.
    if ((event as InputEvent).isComposing) return
    this.debounce.call(() => this.formTarget.requestSubmit())
  }

  keydown(event: KeyboardEvent): void {
    if (event.target !== this.fieldTarget || event.isComposing) return

    if (event.key === "ArrowDown") {
      const first = this.suggestionTargets[0]
      if (!first) return
      event.preventDefault()
      first.focus()
    } else if (clearsOnEscape(event.key, this.fieldTarget.value)) {
      event.preventDefault()
      event.stopPropagation()
      this.fieldTarget.value = ""
      this.debounce.cancel()
      this.formTarget.requestSubmit()
    }
  }

  navigate(event: KeyboardEvent): void {
    const suggestions = this.suggestionTargets
    const index = suggestions.indexOf(event.currentTarget as HTMLElement)
    if (index < 0) return

    if (event.key === "ArrowDown") {
      event.preventDefault()
      suggestions[Math.min(index + 1, suggestions.length - 1)].focus()
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      const previous = suggestions[index - 1] ?? this.fieldTarget
      previous.focus()
    } else if (event.key === "Escape") {
      event.preventDefault()
      this.fieldTarget.focus()
    }
  }

  submitted(): void {
    this.debounce.cancel()
  }

  loaded(event: Event): void {
    const frame = event.target
    if (!(frame instanceof HTMLElement) || frame.id !== this.frameValue) return

    this.statusTarget.textContent = summaryOf(frame.querySelector("[data-daily-pixel-search-summary]")?.textContent)
  }
}

import { Controller } from "@hotwired/stimulus"
import { postJson } from "../lib/request"

let switchedTab = false

export default class extends Controller<HTMLElement> {
  static values = { url: String, current: String, kept: String }

  declare readonly urlValue: string
  declare readonly currentValue: string
  declare readonly keptValue: string
  declare readonly hasKeptValue: boolean

  connect(): void {
    if (document.documentElement.hasAttribute("data-turbo-preview")) return

    if (switchedTab) {
      switchedTab = false
      document.querySelector<HTMLElement>("#main h1")?.focus()
    }
    if (this.hasKeptValue && this.currentValue !== this.keptValue) this.keep()
  }

  follow(event: Event): void {
    const link = event.currentTarget as HTMLElement
    if (link.getAttribute("aria-current") !== "page") switchedTab = true
  }

  private keep(): void {
    postJson(this.urlValue, { tab: this.currentValue }, { keepalive: true }).catch(ignoreFailedKeep)
  }
}

function ignoreFailedKeep(): void {
  // The trades tab keeps leading to the previous sub-tab until the next visit posts again.
}

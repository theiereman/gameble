import { Controller } from "@hotwired/stimulus"
import { postJson } from "../lib/request"

export default class extends Controller<HTMLElement> {
  static values = { url: String, upTo: String }

  declare readonly urlValue: string
  declare readonly upToValue: string

  private posted = false

  connect(): void {
    if (this.posted || document.documentElement.hasAttribute("data-turbo-preview")) return
    this.posted = true

    postJson(this.urlValue, { up_to: this.upToValue }, { keepalive: true }).catch(ignoreFailedWatermark)
  }
}

function ignoreFailedWatermark(): void {
  // The cards stay new until the next visit posts again.
}

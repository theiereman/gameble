import { Controller } from "@hotwired/stimulus"
import { postJson } from "../lib/request"

export default class extends Controller<HTMLElement> {
  static values = { url: String }

  declare readonly urlValue: string

  private posted = false

  connect(): void {
    if (this.posted || document.documentElement.hasAttribute("data-turbo-preview")) return
    this.posted = true

    postJson(this.urlValue, undefined, { keepalive: true }).catch(ignoreFailedMark)
  }
}

function ignoreFailedMark(): void {
  // A missed beacon is posted again by the next visit.
}

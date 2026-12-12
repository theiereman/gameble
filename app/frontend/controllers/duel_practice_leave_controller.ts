import { Controller } from "@hotwired/stimulus"
import { postForm } from "../lib/request"

// Ends the practice duel as its board is left for another screen; a reload keeps it.
export default class extends Controller<HTMLElement> {
  static values = { url: String }

  declare readonly urlValue: string

  left(event: CustomEvent<{ url: string }>): void {
    if (new URL(event.detail.url, location.href).pathname === location.pathname) return
    postForm(this.urlValue, new URLSearchParams(), { keepalive: true }).catch(() => {})
  }
}

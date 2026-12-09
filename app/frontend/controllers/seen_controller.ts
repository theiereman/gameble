import { Controller } from "@hotwired/stimulus"
import { csrfToken } from "../lib/booster_page"
import { sendSeen } from "../lib/seen"

export default class extends Controller<HTMLElement> {
  static values = { url: String }

  declare readonly urlValue: string

  connect(): void {
    void sendSeen({ url: this.urlValue, csrfToken: csrfToken() })
  }
}

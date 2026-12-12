import { Controller } from "@hotwired/stimulus"
import { sendSeen } from "../lib/seen"

export default class extends Controller<HTMLElement> {
  static values = { url: String }

  declare readonly urlValue: string

  connect(): void {
    void sendSeen(this.urlValue)
  }
}

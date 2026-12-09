import { Controller } from "@hotwired/stimulus"
import { postJson } from "../lib/request"

export default class extends Controller<HTMLElement> {
  static values = { url: String }

  declare readonly urlValue: string

  record(): void {
    postJson(this.urlValue, undefined, { keepalive: true }).catch(ignoreFailedRecord)
  }
}

function ignoreFailedRecord(): void {
  // The next click on the link posts again.
}

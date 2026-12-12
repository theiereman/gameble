import { Controller } from "@hotwired/stimulus"
import { clearFilters } from "../lib/deck_filters"

export default class extends Controller<HTMLElement> {
  static targets = ["form"]

  declare readonly formTarget: HTMLFormElement

  clear(): void {
    clearFilters(this.formTarget)
  }

  // The route of an action that only stops its event: Escape closing a filter sheet keeps the chosen card.
  keep(): void {}
}

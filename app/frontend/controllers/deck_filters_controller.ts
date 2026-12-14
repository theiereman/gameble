import { Controller } from "@hotwired/stimulus"
import { clearFilters, resetValues, valuesMoved } from "../lib/deck_filters"

export default class extends Controller<HTMLElement> {
  static targets = ["form", "values", "valuesReset"]

  declare readonly formTarget: HTMLFormElement
  declare readonly valuesTarget: HTMLElement
  declare readonly hasValuesTarget: boolean
  declare readonly valuesResetTarget: HTMLButtonElement
  declare readonly hasValuesResetTarget: boolean

  valuesResetTargetConnected(): void {
    this.showValuesReset()
  }

  clear(): void {
    clearFilters(this.formTarget)
  }

  valuesChanged(): void {
    this.showValuesReset()
  }

  resetValues(): void {
    resetValues(this.valuesTarget)
  }

  // The route of an action that only stops its event: Escape closing a filter sheet keeps the chosen card.
  keep(): void {}

  private showValuesReset(): void {
    if (this.hasValuesTarget && this.hasValuesResetTarget)
      this.valuesResetTarget.hidden = !valuesMoved(this.valuesTarget)
  }
}

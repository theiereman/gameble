import { Controller } from "@hotwired/stimulus"
import { counterText, isOver } from "../lib/name_counter"

export default class extends Controller<HTMLElement> {
  static targets = ["input", "count"]
  static values = { max: Number }

  declare readonly inputTarget: HTMLInputElement
  declare readonly countTarget: HTMLElement
  declare readonly maxValue: number

  update(): void {
    const length = this.inputTarget.value.length
    this.countTarget.textContent = counterText(length, this.maxValue)
    this.countTarget.classList.toggle("squad-form__counter--over", isOver(length, this.maxValue))
  }
}

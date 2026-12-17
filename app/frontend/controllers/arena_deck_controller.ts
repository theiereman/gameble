import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLElement> {
  static targets = ["box", "count"]
  static values = { size: Number }

  declare readonly boxTargets: HTMLInputElement[]
  declare readonly countTarget: HTMLElement
  declare sizeValue: number

  private locked = new Set<HTMLInputElement>()

  connect(): void {
    this.locked = new Set(this.boxTargets.filter((box) => box.disabled))
    this.toggle()
  }

  toggle(): void {
    const picked = this.boxTargets.filter((box) => box.checked).length
    const full = picked >= this.sizeValue
    this.countTarget.textContent = String(picked)
    this.element.classList.toggle("arena-deck--full", full)
    for (const box of this.boxTargets) {
      if (!this.locked.has(box)) box.disabled = full && !box.checked
    }
  }
}

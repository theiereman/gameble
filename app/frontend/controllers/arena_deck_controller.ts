import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLElement> {
  static targets = ["box", "count", "pip", "tally"]
  static values = { size: Number }

  declare readonly boxTargets: HTMLInputElement[]
  declare readonly countTarget: HTMLElement
  declare readonly pipTargets: HTMLElement[]
  declare readonly tallyTargets: HTMLElement[]
  declare sizeValue: number

  private locked = new Set<HTMLInputElement>()

  connect(): void {
    this.locked = new Set(this.boxTargets.filter((box) => box.disabled))
    this.toggle()
  }

  toggle(): void {
    const picked = this.boxTargets.filter((box) => box.checked)
    const full = picked.length >= this.sizeValue
    this.countTarget.textContent = String(picked.length)
    this.pipTargets.forEach((pip, at) => pip.classList.toggle("arena-deck__pip--filled", at < picked.length))
    for (const tally of this.tallyTargets) {
      const count = picked.filter((box) => box.dataset.family === tally.dataset.family).length
      tally.textContent = String(count)
      tally.parentElement?.classList.toggle("arena-deck__tally-link--some", count > 0)
    }
    this.element.classList.toggle("arena-deck--full", full)
    for (const box of this.boxTargets) {
      if (!this.locked.has(box)) box.disabled = full && !box.checked
    }
  }
}

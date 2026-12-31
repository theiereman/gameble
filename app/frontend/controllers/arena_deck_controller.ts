import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLElement> {
  static targets = ["box", "count", "pick", "slot", "tally"]
  static values = { size: Number }

  declare readonly boxTargets: HTMLInputElement[]
  declare readonly countTarget: HTMLElement
  declare readonly pickTargets: HTMLElement[]
  declare readonly slotTargets: HTMLElement[]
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
    const slugs = new Set(picked.map((box) => box.value))
    for (const pick of this.pickTargets) pick.hidden = !slugs.has(pick.dataset.slug ?? "")
    this.slotTargets.forEach((slot, at) => (slot.hidden = at < picked.length))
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

  drop({ currentTarget, detail }: MouseEvent): void {
    const picks = this.pickTargets.filter((pick) => !pick.hidden)
    const at = picks.findIndex((pick) => pick.contains(currentTarget as Node))
    const box = this.boxTargets.find((box) => box.value === picks[at]?.dataset.slug)
    if (!box) return
    box.checked = false
    this.toggle()
    const byKeyboard = detail === 0
    if (!byKeyboard) return
    const neighbour = picks[at + 1] ?? picks[at - 1]
    neighbour?.querySelector("button")?.focus({ preventScroll: true })
  }
}

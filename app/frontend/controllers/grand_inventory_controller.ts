import { Controller } from "@hotwired/stimulus"
import { afterLoad, type Pending, pressed, SCREEN_FRAME } from "../lib/grand_inventory"

export default class extends Controller<HTMLElement> {
  static targets = ["chip", "status"]

  declare readonly chipTargets: HTMLButtonElement[]
  declare readonly statusTarget: HTMLElement

  private pending: Pending = null

  disconnect(): void {
    this.pending = null
  }

  chooseScope(event: SubmitEvent): void {
    const chosen = event.submitter instanceof HTMLButtonElement ? event.submitter : null
    if (!chosen || !this.chipTargets.includes(chosen)) return

    pressed(this.chipTargets, chosen).forEach((on, index) =>
      this.chipTargets[index]?.setAttribute("aria-pressed", String(on)),
    )
    this.statusTarget.textContent = ""
    this.pending = "scope"
  }

  loaded(event: Event): void {
    const frame = event.target
    if (!(frame instanceof HTMLElement) || frame.id !== SCREEN_FRAME) return

    const step = afterLoad(this.pending)
    this.pending = null
    if (step === "announce") this.announce(frame)
  }

  private announce(frame: HTMLElement): void {
    this.chipTargets.find((chip) => chip.getAttribute("aria-pressed") === "true")?.focus({ preventScroll: true })
    const status = frame.querySelector<HTMLElement>("[data-grand-inventory-status]")?.textContent?.trim() ?? ""
    this.statusTarget.textContent = status
  }
}

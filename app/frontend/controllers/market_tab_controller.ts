import { Controller } from "@hotwired/stimulus"
import { takeFrameAddress } from "../lib/frame_address"

export default class extends Controller<HTMLElement> {
  static targets = ["screen", "chips"]

  declare readonly screenTarget: HTMLElement
  declare readonly chipsTarget: HTMLElement

  chipsTargetConnected(chips: HTMLElement): void {
    const current = chips.querySelector<HTMLElement>(".tabs__tab--current")
    if (current) this.clearEdges(chips, current)
  }

  showChip(event: FocusEvent): void {
    this.clearEdges(this.chipsTarget, event.target as HTMLElement)
  }

  arrive(): void {
    takeFrameAddress(this.element)
    const title = this.screenTarget.dataset.title
    if (title) document.title = title
  }

  // Browsers leave a partly visible chip where it is on focus, half under the row's fade.
  private clearEdges(chips: HTMLElement, chip: HTMLElement): void {
    const clearance = parseFloat(getComputedStyle(chip).scrollMarginInlineEnd) || 0
    const row = chips.getBoundingClientRect()
    const box = chip.getBoundingClientRect()
    chips.scrollLeft += Math.max(0, box.right + clearance - row.right) - Math.max(0, row.left - box.left)
  }
}

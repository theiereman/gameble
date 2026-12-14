import { Controller } from "@hotwired/stimulus"
import { NARROW_QUERY } from "../lib/breakpoints"

const BOARD_FRAME = "trade-board-frame"

export default class extends Controller<HTMLElement> {
  static targets = ["row", "title"]

  declare readonly rowTargets: HTMLAnchorElement[]
  declare readonly titleTarget: HTMLElement
  declare readonly hasTitleTarget: boolean

  follow(event: MouseEvent): void {
    const chosen = event.currentTarget
    if (!(chosen instanceof HTMLAnchorElement) || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const singleColumn = window.matchMedia(NARROW_QUERY).matches
    chosen.dataset.turboFrame = singleColumn ? "_top" : BOARD_FRAME
    if (singleColumn) return

    for (const row of this.rowTargets) {
      if (row === chosen) row.setAttribute("aria-current", "page")
      else row.removeAttribute("aria-current")
    }
  }

  boardShown(event: Event): void {
    if (!(event.target instanceof HTMLElement) || event.target.id !== BOARD_FRAME) return

    this.element.classList.replace("trades--list", "trades--board")
    if (this.hasTitleTarget && this.titleTarget.dataset.title) document.title = this.titleTarget.dataset.title
  }
}

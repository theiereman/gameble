import { Controller } from "@hotwired/stimulus"

const BOARD_FRAME = "trade-board-frame"

export default class extends Controller<HTMLElement> {
  static targets = ["title"]

  declare readonly titleTarget: HTMLElement
  declare readonly hasTitleTarget: boolean

  boardShown(event: Event): void {
    if (!(event.target instanceof HTMLElement) || event.target.id !== BOARD_FRAME) return

    this.element.classList.replace("trades--list", "trades--board")
    if (this.hasTitleTarget && this.titleTarget.dataset.title) document.title = this.titleTarget.dataset.title
  }
}

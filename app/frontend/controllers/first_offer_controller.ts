import { Controller } from "@hotwired/stimulus"
import { getItem, setItem } from "../lib/storage"

type Sheet = { open(opener: HTMLElement): void }

// A bottom sheet that opens by itself on the first visit, and never again on this device.
export default class extends Controller<HTMLElement> {
  static targets = ["opener"]
  static outlets = ["bottom-sheet"]
  static values = { seenKey: String }

  declare readonly openerTarget: HTMLElement
  declare seenKeyValue: string

  // The outlet is reported before the sheet's own connect has run: the sheet is opened once it has.
  bottomSheetOutletConnected(sheet: Controller): void {
    queueMicrotask(() => this.offer(sheet as unknown as Sheet))
  }

  private offer(sheet: Sheet): void {
    if (getItem(this.seenKeyValue) !== null || document.querySelector("dialog[open]")) return
    setItem(this.seenKeyValue, "1")
    sheet.open(this.openerTarget)
  }
}

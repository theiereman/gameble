import { Controller } from "@hotwired/stimulus"
import { dismisses, dragOffset, heldSheet, pullSheet, putSheetBack, slideOut, type HeldSheet } from "../lib/sheet_drag"

const PHONE = "(max-width: 719px)"

type Drag = HeldSheet & { pointerId: number; startY: number }

// Any sheet is pulled down by its bar to close it, through its own close button: a sheet that asks before closing still does.
export default class extends Controller<HTMLElement> {
  private drag: Drag | undefined

  disconnect(): void {
    this.letGo()
  }

  grab(event: PointerEvent): void {
    if (event.pointerType === "mouse" || !event.isPrimary || this.drag || !window.matchMedia(PHONE).matches) return
    const held = heldSheet(event.target)
    if (!held) return
    this.drag = { ...held, pointerId: event.pointerId, startY: event.clientY }
    held.sheet.dataset.dragging = ""
    document.addEventListener("pointermove", this.move)
    document.addEventListener("pointerup", this.release)
    document.addEventListener("pointercancel", this.cancel)
  }

  private readonly move = (event: PointerEvent): void => {
    if (event.pointerId !== this.drag?.pointerId) return
    pullSheet(this.drag.sheet, dragOffset(this.drag.startY, event.clientY))
  }

  private readonly release = (event: PointerEvent): void => {
    if (event.pointerId !== this.drag?.pointerId) return
    const { sheet, close, startY } = this.drag
    const dismissed = dismisses(dragOffset(startY, event.clientY), sheet.getBoundingClientRect().height)
    this.letGo()
    if (dismissed) slideOut(sheet, () => close.click())
  }

  private readonly cancel = (event: PointerEvent): void => {
    if (event.pointerId === this.drag?.pointerId) this.letGo()
  }

  private letGo(): void {
    document.removeEventListener("pointermove", this.move)
    document.removeEventListener("pointerup", this.release)
    document.removeEventListener("pointercancel", this.cancel)
    if (!this.drag) return
    delete this.drag.sheet.dataset.dragging
    putSheetBack(this.drag.sheet)
    this.drag = undefined
  }
}

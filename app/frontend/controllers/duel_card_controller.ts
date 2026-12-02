import { Controller } from "@hotwired/stimulus"
import { isDrag, type Box, type Point } from "../lib/duel"

export type CardRef = { side: string; index: string; front: boolean }

export type DragDetail = { phase: "move" | "end" | "cancel"; index: string; x: number; y: number }

export type CardView = { shooter: boolean; targetable: boolean; locked: boolean; figure: Node[] | null }

export default class extends Controller<HTMLElement> {
  static targets = ["figure"]
  static values = { draggable: Boolean }

  declare readonly hasFigureTarget: boolean
  declare readonly figureTarget: HTMLElement
  declare readonly draggableValue: boolean

  private start: Point | null = null
  private dragging = false
  private swallowClick = false

  get ref(): CardRef {
    const { side = "", index = "", front } = this.element.dataset
    return { side, index, front: front === "true" }
  }

  box(): Box {
    const { left, top, right, bottom } = this.element.getBoundingClientRect()
    return { token: this.ref.index, left, top, right, bottom }
  }

  show(view: CardView): void {
    this.element.toggleAttribute("data-shooter", view.shooter)
    this.element.toggleAttribute("data-targetable", view.targetable)
    this.element.toggleAttribute("data-locked", view.locked)
    if (!this.hasFigureTarget) return
    this.figureTarget.hidden = view.figure === null
    this.figureTarget.replaceChildren(...(view.figure ?? []))
  }

  release(): void {
    if (this.dragging) this.swallowClick = true
    this.start = null
    this.dragging = false
  }

  click(event: MouseEvent): void {
    if (this.swallowClick && event.detail > 0) {
      this.swallowClick = false
      return
    }
    this.dispatch("tap", { detail: this.ref })
  }

  down(event: PointerEvent): void {
    if (!this.draggableValue || !event.isPrimary || event.button !== 0) return
    this.swallowClick = false
    this.start = { x: event.clientX, y: event.clientY }
    this.element.setPointerCapture(event.pointerId)
  }

  move(event: PointerEvent): void {
    const at = { x: event.clientX, y: event.clientY }
    if (!this.start || (!this.dragging && !isDrag(this.start, at))) return
    this.dragging = true
    this.dispatch("drag", { detail: { phase: "move", index: this.ref.index, ...at } satisfies DragDetail })
  }

  up(event: PointerEvent): void {
    const dropped = this.dragging
    this.release()
    if (!dropped) return
    this.dispatch("drag", {
      detail: { phase: "end", index: this.ref.index, x: event.clientX, y: event.clientY } satisfies DragDetail,
    })
  }

  abort(): void {
    const dragged = this.dragging
    this.release()
    if (dragged)
      this.dispatch("drag", { detail: { phase: "cancel", index: this.ref.index, x: 0, y: 0 } satisfies DragDetail })
  }
}

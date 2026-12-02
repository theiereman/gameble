import { Controller } from "@hotwired/stimulus"
import { motionReduced } from "../lib/motion"
import type { Point } from "../lib/duel"

const RETRACT_MS = 150

export default class extends Controller<HTMLElement> {
  private hiding = 0

  follow(from: Point, at: Point, snapped: Point | null): void {
    window.clearTimeout(this.hiding)
    const end = snapped ?? at
    this.place(from, end)
    this.element.toggleAttribute("data-locked", snapped !== null)
    this.element.removeAttribute("data-retracting")
    this.element.hidden = false
  }

  retract(): void {
    window.clearTimeout(this.hiding)
    if (this.element.hidden) return
    this.element.setAttribute("data-retracting", "")
    this.hiding = window.setTimeout(() => this.hide(), motionReduced() ? 0 : RETRACT_MS)
  }

  hide(): void {
    window.clearTimeout(this.hiding)
    this.element.hidden = true
    this.element.removeAttribute("data-retracting")
    this.element.removeAttribute("data-locked")
  }

  sweep(from: Point, to: Point, ms: number): Promise<void> {
    this.place(from, to)
    this.element.setAttribute("data-sweeping", "")
    this.element.hidden = false
    return new Promise((resolve) => {
      window.setTimeout(() => {
        this.element.removeAttribute("data-sweeping")
        this.hide()
        resolve()
      }, ms)
    })
  }

  private place(from: Point, to: Point): void {
    const style = this.element.style
    style.setProperty("--x0", `${from.x}px`)
    style.setProperty("--y0", `${from.y}px`)
    style.setProperty("--x", `${to.x}px`)
    style.setProperty("--y", `${to.y}px`)
    style.setProperty("--len", `${Math.hypot(to.x - from.x, to.y - from.y)}px`)
    style.setProperty("--angle", `${Math.atan2(to.y - from.y, to.x - from.x)}rad`)
  }
}

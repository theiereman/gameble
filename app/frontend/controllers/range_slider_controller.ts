import { Controller } from "@hotwired/stimulus"
import { writeData, writeText } from "../lib/dom_writes"
import { spanOf, stopAtOtherThumb } from "../lib/range_slider"

export default class extends Controller<HTMLElement> {
  static targets = ["low", "high", "track", "output"]

  declare readonly lowTarget: HTMLInputElement
  declare readonly highTarget: HTMLInputElement
  declare readonly trackTarget: HTMLElement
  declare readonly outputTarget: HTMLElement

  connect(): void {
    this.draw()
  }

  moved(event: Event): void {
    stopAtOtherThumb(this.lowTarget, this.highTarget, event.target)
    this.draw()
  }

  private draw(): void {
    const { from, to, lowOnTop } = spanOf(this.lowTarget, this.highTarget)
    this.trackTarget.style.setProperty("--from", String(from))
    this.trackTarget.style.setProperty("--to", String(to))
    writeData(this.trackTarget, "lowOnTop", lowOnTop ? "" : null)
    writeText(this.outputTarget, `${this.lowTarget.value} – ${this.highTarget.value}`)
  }
}

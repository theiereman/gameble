import { Controller } from "@hotwired/stimulus"
import { writeText } from "../lib/dom_writes"
import { orderThumbs, spanOf, valuesOf } from "../lib/range_slider"

export default class extends Controller<HTMLElement> {
  static targets = ["low", "high", "track", "output"]

  declare readonly lowTarget: HTMLInputElement
  declare readonly highTarget: HTMLInputElement
  declare readonly trackTarget: HTMLElement
  declare readonly outputTarget: HTMLElement

  connect(): void {
    this.draw()
  }

  moved(): void {
    this.draw()
  }

  released(): void {
    orderThumbs(this.lowTarget, this.highTarget)
    this.draw()
  }

  private draw(): void {
    const { from, to } = spanOf(this.lowTarget, this.highTarget)
    this.trackTarget.style.setProperty("--from", String(from))
    this.trackTarget.style.setProperty("--to", String(to))
    writeText(this.outputTarget, valuesOf(this.lowTarget, this.highTarget).join(" – "))
  }
}

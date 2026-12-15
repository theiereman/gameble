import { Controller } from "@hotwired/stimulus"
import { MISS_TONE_MS, ROLL_MS, rollFrames, type FigureReaction } from "../lib/daily_pixel"

const ROLL_EASING = "cubic-bezier(.2, .8, .2, 1)"

export default class extends Controller<HTMLElement> {
  static targets = ["digits"]
  static values = { key: String }

  declare readonly digitsTarget: HTMLElement
  declare readonly keyValue: string

  private toneTimer = 0

  disconnect(): void {
    window.clearTimeout(this.toneTimer)
  }

  get text(): string {
    return this.digitsTarget.textContent?.trim() ?? ""
  }

  show(reaction: FigureReaction): void {
    if (reaction.tone === "miss") this.markMiss()
    if (reaction.roll && typeof this.digitsTarget.animate === "function") {
      this.digitsTarget.animate(rollFrames(), { duration: ROLL_MS, easing: ROLL_EASING })
    }
  }

  private markMiss(): void {
    this.element.classList.add("daily-pixel__figure--miss")
    window.clearTimeout(this.toneTimer)
    this.toneTimer = window.setTimeout(() => this.element.classList.remove("daily-pixel__figure--miss"), MISS_TONE_MS)
  }
}

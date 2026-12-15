import { Controller } from "@hotwired/stimulus"
import { MISS_TONE_MS, ROLL_MS, digitRolls, rollFrames, type FigureReaction } from "../lib/daily_pixel"

const ROLL_EASING = "cubic-bezier(.2, .8, .2, 1)"

export default class extends Controller<HTMLElement> {
  static targets = ["digit"]
  static values = { key: String, text: String }

  declare readonly digitTargets: HTMLElement[]
  declare readonly keyValue: string
  declare readonly textValue: string

  private toneTimer = 0

  disconnect(): void {
    window.clearTimeout(this.toneTimer)
  }

  get text(): string {
    return this.textValue
  }

  show(reaction: FigureReaction): void {
    if (reaction.tone === "miss") this.markMiss()
    if (reaction.roll) this.roll(reaction.from)
  }

  private roll(from: string): void {
    for (const move of digitRolls(from, this.textValue)) {
      const strip = this.digitTargets[move.position]?.firstElementChild
      if (strip && typeof strip.animate === "function") {
        strip.animate(rollFrames(move.from, move.to), { duration: ROLL_MS, easing: ROLL_EASING })
      }
    }
  }

  private markMiss(): void {
    this.element.classList.add("daily-pixel__figure--miss")
    window.clearTimeout(this.toneTimer)
    this.toneTimer = window.setTimeout(() => this.element.classList.remove("daily-pixel__figure--miss"), MISS_TONE_MS)
  }
}

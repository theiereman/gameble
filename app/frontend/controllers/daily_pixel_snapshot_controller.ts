import { Controller } from "@hotwired/stimulus"
import type { Snapshot } from "../lib/daily_pixel"

export default class extends Controller<HTMLElement> {
  static values = { attempts: Number, misses: Number, finished: Boolean, puzzle: String }

  declare readonly attemptsValue: number
  declare readonly missesValue: number
  declare readonly finishedValue: boolean
  declare readonly puzzleValue: string

  connect(): void {
    const detail: Snapshot = {
      attempts: this.attemptsValue,
      misses: this.missesValue,
      finished: this.finishedValue,
      puzzle: this.puzzleValue,
    }
    this.dispatch("shown", { detail })
  }
}

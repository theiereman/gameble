import { Controller } from "@hotwired/stimulus"
import { secondsLeft, secondsText } from "../lib/duel_lanes_countdown"

const ALERT_SECONDS = 10

// The server may be more than a turn away from its deadline while a reveal is staged: the figure stops at the cap.
export default class extends Controller<HTMLElement> {
  static targets = ["seconds", "spoken"]
  static values = { seconds: Number, cap: Number, format: String, spoken: String, spokenOne: String }

  declare readonly secondsTarget: HTMLElement
  declare readonly secondsValue: number
  declare readonly capValue: number
  declare readonly formatValue: string
  declare readonly spokenTarget: HTMLElement
  declare readonly spokenValue: string
  declare readonly spokenOneValue: string

  private deadline = 0
  private timer = 0

  connect(): void {
    this.deadline = performance.now() + this.secondsValue * 1000
    this.tick()
  }

  disconnect(): void {
    window.clearTimeout(this.timer)
  }

  private tick(): void {
    const left = secondsLeft(this.deadline, performance.now())
    const shown = Math.min(left, this.capValue)
    this.secondsTarget.textContent = secondsText(this.formatValue, shown)
    this.spokenTarget.textContent = secondsText(shown === 1 ? this.spokenOneValue : this.spokenValue, shown)
    this.element.toggleAttribute("data-alert", shown <= ALERT_SECONDS)
    this.element.style.setProperty("--clock-left", String(shown / this.capValue))
    this.timer =
      left > 0
        ? window.setTimeout(() => this.tick(), this.deadline - performance.now() - (left - 1) * 1000)
        : window.setTimeout(() => this.dispatch("expired"))
  }
}

import { Controller } from "@hotwired/stimulus"
import { motionReduced } from "../lib/motion"

const ALERT_SECONDS = 3

export default class extends Controller<HTMLElement> {
  static targets = ["seconds", "dial"]
  static values = { seconds: Number, total: Number, format: String }

  declare readonly secondsTarget: HTMLElement
  declare readonly dialTarget: HTMLElement
  declare readonly secondsValue: number
  declare readonly totalValue: number
  declare readonly formatValue: string

  private deadline = 0
  private timer = 0

  connect(): void {
    this.deadline = performance.now() + this.secondsValue * 1000
    this.element.style.setProperty("--clock-total", `${this.totalValue}s`)
    this.element.style.setProperty("--clock-elapsed", `${this.totalValue - this.secondsValue}s`)
    this.tick()
  }

  disconnect(): void {
    window.clearTimeout(this.timer)
  }

  private tick(): void {
    const left = Math.max(0, Math.ceil((this.deadline - performance.now()) / 1000))
    this.secondsTarget.textContent = this.formatValue.replace("%{seconds}", String(left))
    const alert = left <= ALERT_SECONDS
    this.element.toggleAttribute("data-alert", alert)
    if (alert && left > 0 && !motionReduced()) this.thump()
    if (left > 0)
      this.timer = window.setTimeout(() => this.tick(), this.deadline - performance.now() - (left - 1) * 1000)
  }

  private thump(): void {
    this.dialTarget.animate([{ scale: "1.25" }, { scale: "0.95", offset: 0.4 }, { scale: "1" }], {
      duration: 240,
      easing: "steps(3, end)",
    })
  }
}

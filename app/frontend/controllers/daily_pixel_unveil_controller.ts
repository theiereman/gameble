import { Controller } from "@hotwired/stimulus"
import { SETTLE_MS, STEP_MS, VICTORY_HOLD_MS, squareCrop } from "../lib/daily_pixel_unveil"
import { motionReduced } from "../lib/motion"

export default class extends Controller<HTMLElement> {
  static targets = ["canvas", "cover", "victory"]
  static values = { sizes: Array, anchor: Number, animate: Boolean }

  declare readonly canvasTarget: HTMLCanvasElement
  declare readonly coverTarget: HTMLImageElement
  declare readonly victoryTarget: HTMLElement
  declare readonly hasVictoryTarget: boolean
  declare readonly sizesValue: number[]
  declare readonly anchorValue: number
  declare readonly animateValue: boolean

  private timers: number[] = []

  connect(): void {
    if (!this.animateValue || motionReduced() || this.sizesValue.length === 0) return
    if (this.coverTarget.complete) this.start()
    else this.coverTarget.addEventListener("load", () => this.start(), { once: true })
    this.coverTarget.addEventListener("error", () => this.finish(), { once: true })
  }

  disconnect(): void {
    this.timers.forEach((timer) => window.clearTimeout(timer))
    this.timers = []
  }

  private start(): void {
    const context = this.canvasTarget.getContext("2d")
    if (!context || this.coverTarget.naturalWidth === 0) return this.finish()

    this.element.classList.add("is-unveiling")
    this.canvasTarget.hidden = false
    this.sizesValue.forEach((size, index) => this.later(() => this.draw(context, size), index * STEP_MS))
    this.later(() => this.settle(), this.sizesValue.length * STEP_MS)
  }

  private draw(context: CanvasRenderingContext2D, size: number): void {
    const { naturalWidth, naturalHeight } = this.coverTarget
    const { x, y, side } = squareCrop(naturalWidth, naturalHeight, this.anchorValue)
    const full = this.canvasTarget.width
    context.imageSmoothingEnabled = true
    context.drawImage(this.coverTarget, x, y, side, side, 0, 0, size, size)
    context.imageSmoothingEnabled = false
    context.drawImage(this.canvasTarget, 0, 0, size, size, 0, 0, full, full)
  }

  private settle(): void {
    this.element.classList.add("is-settling")
    if (this.hasVictoryTarget) this.victoryTarget.hidden = false
    this.later(() => this.finish(), SETTLE_MS + (this.hasVictoryTarget ? VICTORY_HOLD_MS : 0))
  }

  private finish(): void {
    this.canvasTarget.hidden = true
    if (this.hasVictoryTarget) this.victoryTarget.hidden = true
    this.element.classList.remove("is-unveiling", "is-settling")
  }

  private later(action: () => void, delay: number): void {
    this.timers.push(window.setTimeout(action, delay))
  }
}

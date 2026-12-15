import { Controller } from "@hotwired/stimulus"
import {
  LIFT_MS,
  SETTLE_MS,
  STEP_MS,
  VICTORY_HOLD_MS,
  liftedFrame,
  squareCrop,
  type Frame,
} from "../lib/daily_pixel_unveil"
import { motionReduced } from "../lib/motion"

const LIFT_EASING = "cubic-bezier(.2, .8, .2, 1)"

export default class extends Controller<HTMLElement> {
  static targets = ["stage", "canvas", "cover", "victory"]
  static values = { sizes: Array, anchor: Number, animate: Boolean }

  declare readonly stageTarget: HTMLElement
  declare readonly canvasTarget: HTMLCanvasElement
  declare readonly coverTarget: HTMLImageElement
  declare readonly victoryTarget: HTMLElement
  declare readonly hasVictoryTarget: boolean
  declare readonly sizesValue: number[]
  declare readonly anchorValue: number
  declare readonly animateValue: boolean

  private timers: number[] = []
  private stopped = false

  connect(): void {
    if (!this.animateValue || motionReduced() || this.sizesValue.length === 0) return
    if (this.coverTarget.complete) void this.run()
    else this.coverTarget.addEventListener("load", () => void this.run(), { once: true })
    this.coverTarget.addEventListener("error", () => this.finish(), { once: true })
  }

  disconnect(): void {
    this.stopped = true
    this.timers.forEach((timer) => window.clearTimeout(timer))
    this.timers = []
  }

  private async run(): Promise<void> {
    const context = this.canvasTarget.getContext("2d")
    if (!context || this.coverTarget.naturalWidth === 0) return this.finish()

    const place = this.frameOf(this.stageTarget.getBoundingClientRect())
    this.element.classList.add("is-unveiling")
    this.canvasTarget.hidden = false
    this.draw(context, this.sizesValue[0])
    this.lift(place)
    await this.move(place, liftedFrame(window.innerWidth, window.innerHeight))

    for (const size of this.sizesValue) {
      this.draw(context, size)
      await this.wait(STEP_MS)
    }

    this.element.classList.add("is-settling")
    if (this.hasVictoryTarget) this.victoryTarget.hidden = false
    await this.wait(SETTLE_MS + (this.hasVictoryTarget ? VICTORY_HOLD_MS : 0))

    if (this.hasVictoryTarget) this.victoryTarget.hidden = true
    this.element.classList.add("is-returning")
    await this.move(liftedFrame(window.innerWidth, window.innerHeight), place)
    this.finish()
  }

  private frameOf(rect: DOMRect): Frame {
    return { left: rect.left, top: rect.top, size: rect.width }
  }

  private lift(place: Frame): void {
    this.stageTarget.classList.add("is-lifted")
    this.place(place)
  }

  private place(frame: Frame): void {
    const style = this.stageTarget.style
    style.left = `${frame.left}px`
    style.top = `${frame.top}px`
    style.width = `${frame.size}px`
    style.height = `${frame.size}px`
  }

  private async move(from: Frame, to: Frame): Promise<void> {
    const css = (frame: Frame) => ({
      left: `${frame.left}px`,
      top: `${frame.top}px`,
      width: `${frame.size}px`,
      height: `${frame.size}px`,
    })
    this.place(to)
    if (typeof this.stageTarget.animate === "function") {
      this.stageTarget.animate([css(from), css(to)], { duration: LIFT_MS, easing: LIFT_EASING })
    }
    await this.wait(LIFT_MS)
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

  private finish(): void {
    this.canvasTarget.hidden = true
    if (this.hasVictoryTarget) this.victoryTarget.hidden = true
    this.element.classList.remove("is-unveiling", "is-settling", "is-returning")
    this.stageTarget.classList.remove("is-lifted")
    this.stageTarget.removeAttribute("style")
  }

  private wait(delay: number): Promise<void> {
    return new Promise((resolve) => {
      this.timers.push(window.setTimeout(() => (this.stopped ? undefined : resolve()), delay))
    })
  }
}

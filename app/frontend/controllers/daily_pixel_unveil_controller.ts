import { Controller } from "@hotwired/stimulus"
import { LIFT_MS, SETTLE_MS, STEP_MS, VICTORY_HOLD_MS, squareCrop, type Frame } from "../lib/daily_pixel_unveil"
import { PHONE_QUERY } from "../lib/breakpoints"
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

    const place = this.frameOf(this.cardArt().getBoundingClientRect())
    this.element.classList.add("is-unveiling")
    this.draw(context, this.sizesValue[0])
    const modal = this.frameOf(this.modal().getBoundingClientRect())
    const lifts = !window.matchMedia(PHONE_QUERY).matches
    if (lifts) {
      this.lift(place)
      await this.move(place, modal)
    } else {
      this.element.scrollIntoView?.({ block: "center" })
    }

    for (const [index, size] of this.sizesValue.entries()) {
      if (index > 0) this.draw(context, size)
      await this.wait(STEP_MS)
    }

    this.drawCardArt(context)
    if (this.hasVictoryTarget) this.victoryTarget.hidden = false
    await this.wait(SETTLE_MS + (this.hasVictoryTarget ? VICTORY_HOLD_MS : 0))

    if (this.hasVictoryTarget) this.victoryTarget.hidden = true
    this.element.classList.add("is-returning")
    await (lifts ? this.move(modal, place) : this.wait(LIFT_MS))
    this.finish()
  }

  private cardArt(): HTMLElement {
    return this.element.querySelector<HTMLElement>(".card__art") ?? this.element
  }

  private modal(): HTMLElement {
    return this.element.closest<HTMLElement>(".daily-pixel") ?? this.element
  }

  private frameOf(rect: DOMRect): Frame {
    return { left: rect.left, top: rect.top, width: rect.width, height: rect.height }
  }

  private lift(place: Frame): void {
    this.stageTarget.classList.add("is-lifted")
    this.place(place)
  }

  private place(frame: Frame): void {
    const style = this.stageTarget.style
    style.left = `${frame.left}px`
    style.top = `${frame.top}px`
    style.width = `${frame.width}px`
    style.height = `${frame.height}px`
  }

  private async move(from: Frame, to: Frame): Promise<void> {
    const css = (frame: Frame) => ({
      left: `${frame.left}px`,
      top: `${frame.top}px`,
      width: `${frame.width}px`,
      height: `${frame.height}px`,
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

  private drawCardArt(context: CanvasRenderingContext2D): void {
    const drawn = this.element.querySelector<HTMLCanvasElement>('.card__art[data-art]:not([data-art="failed"]) canvas')
    if (!drawn) return
    this.canvasTarget.width = drawn.width
    this.canvasTarget.height = drawn.height
    context.drawImage(drawn, 0, 0)
  }

  private finish(): void {
    if (this.hasVictoryTarget) this.victoryTarget.hidden = true
    this.element.classList.remove("is-unveiling", "is-returning")
    this.stageTarget.classList.remove("is-lifted")
    this.stageTarget.removeAttribute("style")
  }

  private wait(delay: number): Promise<void> {
    return new Promise((resolve) => {
      this.timers.push(window.setTimeout(() => (this.stopped ? undefined : resolve()), delay))
    })
  }
}

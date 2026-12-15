import { Controller } from "@hotwired/stimulus"
import {
  MISS_TONE_MS,
  SHAKE_MS,
  VIBRATION_MS,
  figureShown,
  initialState,
  reactionToMiss,
  receive,
  settle,
  untilNextRefresh,
  type Motion,
  type Snapshot,
} from "../lib/daily_pixel"
import { motionReduced } from "../lib/motion"
import type DailyPixelFigureController from "./daily_pixel_figure_controller"

type ReloadableFrame = HTMLElement & { reload(): void }

export default class extends Controller<HTMLElement> {
  static targets = ["board", "help", "note"]
  static values = { boardUrl: String }
  static outlets = ["daily-pixel-figure"]

  declare readonly boardTarget: ReloadableFrame
  declare readonly boardTargets: ReloadableFrame[]
  declare readonly helpTarget: HTMLElement
  declare readonly noteTarget: HTMLElement
  declare readonly boardUrlValue: string
  declare readonly dailyPixelFigureOutlets: DailyPixelFigureController[]

  private state = initialState()
  private refreshTimer = 0
  private settleTimer = 0
  private shakeTimer = 0

  disconnect(): void {
    window.clearTimeout(this.refreshTimer)
    window.clearTimeout(this.settleTimer)
    window.clearTimeout(this.shakeTimer)
  }

  snapshotShown(event: CustomEvent<Snapshot>): void {
    this.state = receive(this.state, event.detail)
    const reaction = reactionToMiss(this.state, this.motion())
    if (reaction.shake) this.shake()
    if (reaction.vibrate) navigator.vibrate(VIBRATION_MS)
    window.clearTimeout(this.settleTimer)
    this.settleTimer = window.setTimeout(() => {
      this.state = settle(this.state)
    }, MISS_TONE_MS)
  }

  dailyPixelFigureOutletConnected(figure: DailyPixelFigureController): void {
    const shown = figureShown(this.state, figure.keyValue, figure.text, this.motion())
    this.state = shown.state
    if (shown.reaction) figure.show(shown.reaction)
  }

  boardTargetConnected(): void {
    this.scheduleRefresh()
  }

  boardTargetDisconnected(): void {
    window.clearTimeout(this.refreshTimer)
  }

  resume(): void {
    if (!document.hidden && this.boardTargets.length > 0) this.refresh()
  }

  keepBoard(event: Event): void {
    if (event.target === this.boardTarget) event.preventDefault()
  }

  toggleHelp(): void {
    const open = this.noteTarget.hidden
    this.noteTarget.hidden = !open
    this.helpTarget.setAttribute("aria-expanded", String(open))
  }

  private refresh(): void {
    window.clearTimeout(this.refreshTimer)
    if (this.waiting()) return this.scheduleRefresh()
    if (this.boardTarget.getAttribute("src")) this.boardTarget.reload()
    else this.boardTarget.setAttribute("src", this.boardUrlValue)
    this.scheduleRefresh()
  }

  private scheduleRefresh(): void {
    window.clearTimeout(this.refreshTimer)
    this.refreshTimer = window.setTimeout(() => this.refresh(), untilNextRefresh(Date.now()))
  }

  private waiting(): boolean {
    return document.hidden || this.element.closest("dialog:not([open])") !== null
  }

  private shake(): void {
    this.element.classList.add("daily-pixel--shake")
    window.clearTimeout(this.shakeTimer)
    this.shakeTimer = window.setTimeout(() => this.element.classList.remove("daily-pixel--shake"), SHAKE_MS)
  }

  private motion(): Motion {
    return { reduced: motionReduced(), canVibrate: typeof navigator.vibrate === "function" }
  }
}

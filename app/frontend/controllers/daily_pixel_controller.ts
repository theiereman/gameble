import { Controller } from "@hotwired/stimulus"
import {
  MISS_TONE_MS,
  SHAKE_MS,
  VIBRATION_MS,
  figureShown,
  initialState,
  justOpened,
  reactionToMiss,
  receive,
  screenStale,
  settle,
  untilNextRefresh,
  type Motion,
  type Snapshot,
} from "../lib/daily_pixel"
import { motionReduced } from "../lib/motion"
import type DailyPixelFigureController from "./daily_pixel_figure_controller"

type ReloadableFrame = HTMLElement & { reload(): void }

export default class extends Controller<HTMLElement> {
  static targets = ["board", "screen", "help", "note"]
  static values = { url: String }
  static outlets = ["daily-pixel-figure"]

  declare readonly boardTarget: ReloadableFrame
  declare readonly hasBoardTarget: boolean
  declare readonly screenTarget: ReloadableFrame
  declare readonly helpTarget: HTMLElement
  declare readonly noteTarget: HTMLElement
  declare readonly urlValue: string
  declare readonly dailyPixelFigureOutlets: DailyPixelFigureController[]

  private state = initialState()
  private refreshTimer = 0
  private settleTimer = 0
  private shakeTimer = 0
  private dialogObserver: MutationObserver | null = null
  private dialogWasOpen = false

  connect(): void {
    this.scheduleRefresh()
    this.refreshWhenDialogOpens()
  }

  disconnect(): void {
    this.dialogObserver?.disconnect()
    this.dialogObserver = null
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

  resume(): void {
    if (!document.hidden && this.hasBoardTarget) this.refresh()
  }

  boardMissing(event: Event): void {
    if (!this.hasBoardTarget || event.target !== this.boardTarget) return
    event.preventDefault()
    this.reload(this.screenTarget)
  }

  boardLoaded(event: Event): void {
    if (!this.hasBoardTarget || event.target !== this.boardTarget) return
    const mark = this.boardTarget.querySelector<HTMLElement>("[data-puzzle]")
    if (!mark) return
    const watch = { puzzle: mark.dataset.puzzle ?? "", finished: mark.dataset.finished === "true" }
    if (screenStale(this.state.snapshot, watch)) this.reload(this.screenTarget)
  }

  toggleHelp(): void {
    const open = this.noteTarget.hidden
    this.noteTarget.hidden = !open
    this.helpTarget.setAttribute("aria-expanded", String(open))
  }

  private refresh(): void {
    window.clearTimeout(this.refreshTimer)
    if (this.waiting()) return this.scheduleRefresh()
    if (this.hasBoardTarget) this.reload(this.boardTarget)
    this.scheduleRefresh()
  }

  private refreshWhenDialogOpens(): void {
    const dialog = this.element.closest("dialog")
    if (!dialog) return
    this.dialogWasOpen = dialog.open
    this.dialogObserver = new MutationObserver(() => {
      const opened = justOpened(this.dialogWasOpen, dialog.open)
      this.dialogWasOpen = dialog.open
      if (opened) this.refresh()
    })
    this.dialogObserver.observe(dialog, { attributes: true, attributeFilter: ["open"] })
  }

  private reload(frame: ReloadableFrame): void {
    if (frame.getAttribute("src")) frame.reload()
    else frame.setAttribute("src", this.urlValue)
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

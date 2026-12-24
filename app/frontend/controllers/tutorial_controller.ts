import { Controller } from "@hotwired/stimulus"
import { motionReduced } from "../lib/motion"
import { getItem, setItem } from "../lib/storage"

export const TUTORIAL_SEEN_KEY = "gameble:duel-tutorial-seen"

type Sheet = { open(opener: HTMLElement): void; close(): void }

// A carousel of short scenes, filmed or drawn, in a bottom sheet, offered by itself until it has been shown once.
export default class extends Controller<HTMLElement> {
  static targets = ["opener", "step", "dot", "back", "next", "nextLabel", "doneLabel"]
  static outlets = ["bottom-sheet"]
  static values = { seenKey: { type: String, default: TUTORIAL_SEEN_KEY }, offered: { type: Boolean, default: true } }

  declare readonly openerTarget: HTMLElement
  declare readonly stepTargets: HTMLElement[]
  declare readonly dotTargets: HTMLElement[]
  declare readonly backTarget: HTMLButtonElement
  declare readonly nextTarget: HTMLButtonElement

  declare readonly nextLabelTarget: HTMLElement
  declare readonly doneLabelTarget: HTMLElement

  declare seenKeyValue: string
  declare offeredValue: boolean

  private index = 0

  // The outlet is reported before the sheet's own connect has run: the sheet is opened once it has.
  bottomSheetOutletConnected(sheet: Controller): void {
    queueMicrotask(() => this.offer(sheet as unknown as Sheet))
  }

  restart(): void {
    this.show(0)
  }

  back(): void {
    const focused = document.activeElement === this.backTarget
    this.show(this.index - 1)
    if (focused && this.index === 0) this.nextTarget.focus()
  }

  next(): void {
    if (this.index < this.stepTargets.length - 1) return this.show(this.index + 1)
    this.sheet.close()
  }

  stop(): void {
    this.stepTargets.forEach((step) => step.querySelector("video")?.pause())
  }

  private offer(sheet: Sheet): void {
    // Another dialog already waits on the player: the tutorial keeps for a later visit.
    if (!this.offeredValue || getItem(this.seenKeyValue) !== null || document.querySelector("dialog[open]")) return
    this.restart()
    sheet.open(this.openerTarget)
  }

  private get sheet(): Sheet {
    return (this as unknown as { bottomSheetOutlet: Sheet }).bottomSheetOutlet
  }

  private show(index: number): void {
    setItem(this.seenKeyValue, "1")
    this.stop()
    this.index = index
    this.stepTargets.forEach((step, position) => (step.hidden = position !== index))
    this.dotTargets.forEach((dot, position) => dot.toggleAttribute("data-current", position === index))
    this.backTarget.hidden = index === 0
    const last = index === this.stepTargets.length - 1
    this.nextLabelTarget.hidden = last
    this.doneLabelTarget.hidden = !last
    const video = this.stepTargets[index]?.querySelector("video")
    if (video) this.play(video)
  }

  // A video is fetched only once its step is shown.
  private play(video: HTMLVideoElement): void {
    if (!video.getAttribute("src")) {
      video.poster = video.dataset.poster ?? ""
      video.src = video.dataset.src ?? ""
    }
    video.muted = true
    video.controls = motionReduced()
    if (video.controls) return
    video.currentTime = 0
    video.play()?.catch(() => (video.controls = true))
  }
}

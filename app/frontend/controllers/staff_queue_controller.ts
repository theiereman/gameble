import { Controller } from "@hotwired/stimulus"
import { onGameble } from "../lib/events"
import { focusAfterDecision, rowIndexOf } from "../lib/staff_queue"

const ANSWER_RENDERED_WITHIN = 1000

type FrameElement = HTMLElement & { reload(): void }

export default class extends Controller<HTMLElement> {
  static targets = ["frame", "title", "row"]
  static values = { url: String }

  declare readonly frameTarget: FrameElement
  declare readonly titleTarget: HTMLElement
  declare readonly rowTargets: HTMLElement[]
  declare readonly urlValue: string

  private stopListening: Array<() => void> = []
  private decidedIndex = -1

  connect(): void {
    this.stopListening = [onGameble("gameble:staff-queue-updated", () => this.refresh())]
  }

  disconnect(): void {
    for (const stop of this.stopListening) stop()
    this.stopListening = []
  }

  // A list the server swapped in after a decision has no address of its own yet.
  private refresh(): void {
    if (this.frameTarget.getAttribute("src")) this.frameTarget.reload()
    else this.frameTarget.setAttribute("src", this.urlValue)
  }

  // The answer's list replaces the frame a repaint after the submit ends; an answer that never does (a stale row, a failure) drops the memory.
  settle(event: Event & { detail?: { success?: boolean } }): void {
    if (event.detail?.success === false) this.decidedIndex = -1
    else setTimeout(() => (this.decidedIndex = -1), ANSWER_RENDERED_WITHIN)
  }

  remember(event: Event): void {
    this.decidedIndex = rowIndexOf(this.rowTargets, event.target)
  }

  frameTargetConnected(): void {
    if (this.decidedIndex < 0) return

    const index = this.decidedIndex
    this.decidedIndex = -1
    focusAfterDecision(this.rowTargets, index, this.titleTarget).focus()
  }
}

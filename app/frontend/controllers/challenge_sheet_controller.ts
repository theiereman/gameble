import { Controller } from "@hotwired/stimulus"
import { onGameble } from "../lib/events"
import "../lib/turbo"

type FrameElement = HTMLElement & { reload(): void }

export default class extends Controller<HTMLElement> {
  static targets = ["form", "frame", "cancel", "done"]

  declare readonly formTarget: HTMLFormElement
  declare readonly frameTarget: FrameElement
  declare readonly hasFrameTarget: boolean
  declare readonly cancelTarget: HTMLElement
  declare readonly hasCancelTarget: boolean

  private dialog?: HTMLDialogElement | null
  private stopListening?: () => void

  private readonly closed = (): void => {
    if (window.Turbo.navigator.currentVisit !== undefined || !this.element.isConnected) return
    if (this.hasCancelTarget) this.cancelTarget.querySelector("form")?.requestSubmit()
    else this.again()
  }

  connect(): void {
    this.dialog = this.element.closest("dialog")
    this.dialog?.addEventListener("close", this.closed)
    this.stopListening = onGameble("gameble:duels-updated", () => this.reloadFrame())
  }

  disconnect(): void {
    this.dialog?.removeEventListener("close", this.closed)
    this.stopListening?.()
    this.stopListening = undefined
  }

  doneTargetConnected(): void {
    this.dialog?.close()
  }

  again(): void {
    if (this.hasFrameTarget) this.frameTarget.hidden = true
    this.formTarget.hidden = false
  }

  private reloadFrame(): void {
    if (!this.hasFrameTarget || this.frameTarget.hidden) return
    const url = this.frameTarget.dataset.url
    if (!url) return
    if (this.frameTarget.getAttribute("src") === url) this.frameTarget.reload()
    else this.frameTarget.setAttribute("src", url)
  }
}

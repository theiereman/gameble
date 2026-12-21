import { Controller } from "@hotwired/stimulus"
import "../lib/turbo"
import { postJson } from "../lib/request"
import { sendSeen } from "../lib/seen"
import { SHOWN_FROM, refreshDelay } from "../lib/service_note"

export default class extends Controller<HTMLElement> {
  static values = { note: String, foldUrl: String, seenUrl: String }
  static targets = ["toggle"]

  declare readonly noteValue: string
  declare readonly foldUrlValue: string
  declare readonly seenUrlValue: string
  declare readonly toggleTarget: HTMLButtonElement

  private refreshTimer?: number

  connect(): void {
    this.scheduleWindowChange()
  }

  disconnect(): void {
    window.clearTimeout(this.refreshTimer)
  }

  seenUrlValueChanged(): void {
    if (this.seenUrlValue && this.element.dataset.open === "true" && this.isShown()) void sendSeen(this.seenUrlValue)
  }

  toggle(): void {
    const open = this.element.dataset.open !== "true"
    this.element.dataset.open = String(open)
    this.toggleTarget.setAttribute("aria-expanded", String(open))
    void this.remember(!open)
  }

  private async remember(folded: boolean): Promise<void> {
    try {
      await postJson(this.foldUrlValue, { note: this.noteValue, folded }, { keepalive: true })
    } catch {
      // Offline: the note simply comes back open.
    }
  }

  private isShown(): boolean {
    return window.matchMedia(SHOWN_FROM).matches
  }

  private scheduleWindowChange(): void {
    window.clearTimeout(this.refreshTimer)
    this.refreshTimer = window.setTimeout(this.windowChanged, refreshDelay(Date.now(), Math.random()))
  }

  private readonly windowChanged = (): void => {
    this.scheduleWindowChange()
    if (this.isShown()) window.Turbo.session.refresh(document.baseURI, { method: "morph", scroll: "preserve" })
  }
}

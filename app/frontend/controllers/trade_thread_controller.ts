import { Controller } from "@hotwired/stimulus"
import { sendSeen } from "../lib/seen"
import { isAtBottom, isSendShortcut, isShown } from "../lib/trade_thread"

export default class extends Controller<HTMLElement> {
  static targets = ["messages", "form", "field", "unsent", "announcements"]
  static values = { readUrl: String }

  declare readonly messagesTarget: HTMLElement
  declare readonly formTarget: HTMLFormElement
  declare readonly hasFormTarget: boolean
  declare readonly fieldTarget: HTMLTextAreaElement
  declare readonly hasFieldTarget: boolean
  declare readonly unsentTarget: HTMLTextAreaElement
  declare readonly hasUnsentTarget: boolean
  declare readonly announcementsTarget: HTMLElement
  declare readonly readUrlValue: string

  private following = true
  private watcher?: MutationObserver
  private announcements?: MutationObserver
  private draft = ""

  connect(): void {
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    this.messagesTarget.addEventListener("scroll", this.noteScroll)
    this.watcher = new MutationObserver(this.follow)
    this.watcher.observe(this.messagesTarget, { childList: true })
    this.announcements = new MutationObserver(this.announce)
    this.announcements.observe(this.announcementsTarget, { childList: true })
    this.markRead()
  }

  disconnect(): void {
    this.messagesTarget.removeEventListener("scroll", this.noteScroll)
    this.watcher?.disconnect()
    this.watcher = undefined
    this.announcements?.disconnect()
    this.announcements = undefined
  }

  keepDraft(event: Event): void {
    if (event.target === this.element && this.hasFieldTarget) this.draft = this.fieldTarget.value
  }

  restoreDraft(event: Event): void {
    if (event.target !== this.element || !this.draft) return
    if (this.hasFieldTarget) {
      this.fieldTarget.value = this.draft
    } else if (this.hasUnsentTarget) {
      this.unsentTarget.value = this.draft
      this.unsentTarget.hidden = false
    }
    this.draft = ""
  }

  shortcut(event: KeyboardEvent): void {
    if (!isSendShortcut(event) || !this.hasFormTarget) return
    event.preventDefault()
    this.formTarget.requestSubmit()
  }

  private readonly noteScroll = (): void => {
    this.following = isAtBottom(this.messagesTarget)
  }

  private readonly follow = (): void => {
    if (this.following) this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    this.markRead()
  }

  private readonly announce = (records: MutationRecord[]): void => {
    for (const record of records) {
      for (const node of Array.from(record.addedNodes)) {
        const notice = node instanceof HTMLElement ? node.dataset.notice : undefined
        if (notice) this.dispatch("arrived", { detail: { notice } })
      }
    }
  }

  private markRead(): void {
    if (document.visibilityState === "visible" && isShown(this.element)) void sendSeen(this.readUrlValue)
  }
}

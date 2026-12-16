import { Controller } from "@hotwired/stimulus"
import { sendSeen } from "../lib/seen"
import { isAtBottom, isSendShortcut } from "../lib/trade_thread"

export default class extends Controller<HTMLElement> {
  static targets = ["messages", "form"]
  static values = { readUrl: String }

  declare readonly messagesTarget: HTMLElement
  declare readonly formTarget: HTMLFormElement
  declare readonly hasFormTarget: boolean
  declare readonly readUrlValue: string

  private following = true
  private watcher?: MutationObserver

  connect(): void {
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    this.messagesTarget.addEventListener("scroll", this.noteScroll)
    this.watcher = new MutationObserver(this.follow)
    this.watcher.observe(this.messagesTarget, { childList: true })
    this.markRead()
  }

  disconnect(): void {
    this.messagesTarget.removeEventListener("scroll", this.noteScroll)
    this.watcher?.disconnect()
    this.watcher = undefined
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

  private markRead(): void {
    if (document.visibilityState === "visible") void sendSeen(this.readUrlValue)
  }
}

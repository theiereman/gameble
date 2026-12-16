import { Controller } from "@hotwired/stimulus"
import { PHONE_QUERY } from "../lib/breakpoints"
import { fillTemplate, isShown, startsBurst } from "../lib/trade_thread"

type Sheet = { open(opener: HTMLElement): void }
type Arrival = { notice: string }

export default class extends Controller<HTMLElement> {
  static targets = ["fold", "count", "unread", "unreadCount", "status", "notice", "sheetBody", "thread", "threadCount"]

  declare readonly foldTarget: HTMLButtonElement
  declare readonly countTarget: HTMLElement
  declare readonly unreadTarget: HTMLElement
  declare readonly unreadCountTarget: HTMLElement
  declare readonly statusTarget: HTMLElement
  declare readonly noticeTarget: HTMLTemplateElement
  declare readonly sheetBodyTarget: HTMLElement
  declare readonly threadTarget: HTMLElement
  declare readonly threadCountTarget: HTMLElement
  declare readonly hasThreadCountTarget: boolean

  private unread = 0
  private lastArrivalAt: number | undefined
  private counts?: MutationObserver
  private phone?: MediaQueryList

  private get sheet(): HTMLDialogElement | null {
    return this.sheetBodyTarget.closest("dialog")
  }

  connect(): void {
    this.unread = Number(this.unreadCountTarget.textContent) || 0
    this.sheet?.addEventListener("close", this.sheetClosed)
    this.phone = window.matchMedia(PHONE_QUERY)
    this.phone.addEventListener("change", this.widthChanged)
    if (this.hasThreadCountTarget) {
      this.counts = new MutationObserver(this.render)
      this.counts.observe(this.threadCountTarget, { childList: true, characterData: true, subtree: true })
    }
  }

  disconnect(): void {
    this.sheet?.removeEventListener("close", this.sheetClosed)
    this.phone?.removeEventListener("change", this.widthChanged)
    this.counts?.disconnect()
    this.counts = undefined
  }

  open(): void {
    const sheet = this.sheet
    if (!sheet) return
    this.sheetBodyTarget.append(this.threadTarget)
    this.unread = 0
    this.render()
    const controller = this.application.getControllerForElementAndIdentifier(
      sheet,
      "bottom-sheet",
    ) as unknown as Sheet | null
    controller?.open(this.foldTarget)
  }

  arrived(event: CustomEvent<Arrival>): void {
    if (isShown(this.threadTarget)) return

    this.unread += 1
    this.render()
    const now = Date.now()
    if (startsBurst(this.lastArrivalAt, now)) this.say(event.detail.notice)
    this.lastArrivalAt = now
  }

  private readonly sheetClosed = (): void => {
    this.element.insertBefore(this.threadTarget, this.foldTarget)
  }

  private readonly widthChanged = (event: MediaQueryListEvent): void => {
    if (!event.matches) this.sheet?.close()
  }

  private readonly render = (): void => {
    if (this.hasThreadCountTarget) this.countTarget.textContent = this.threadCountTarget.textContent
    this.unreadCountTarget.textContent = String(this.unread)
    this.unreadTarget.hidden = this.unread === 0
    const count = this.countTarget.textContent ?? "0"
    const { nameTemplate = "", nameUnreadTemplate = "" } = this.foldTarget.dataset
    this.foldTarget.setAttribute(
      "aria-label",
      this.unread === 0
        ? fillTemplate(nameTemplate, { count })
        : fillTemplate(nameUnreadTemplate, { count, unread: this.unread }),
    )
  }

  private say(notice: string): void {
    const line = this.noticeTarget.content.firstElementChild?.cloneNode(true)
    if (!(line instanceof HTMLElement)) return
    line.textContent = notice
    this.statusTarget.append(line)
  }
}

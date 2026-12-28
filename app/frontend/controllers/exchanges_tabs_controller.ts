import { Controller } from "@hotwired/stimulus"
import { dispatchGameble } from "../lib/events"
import { takeFrameAddress } from "../lib/frame_address"
import { postJson } from "../lib/request"

type MissingFrameDetail = { response: Response; visit: (response: Response) => void }

let switchedTab = false

export default class extends Controller<HTMLElement> {
  static targets = ["tab"]
  static values = { url: String, current: String, kept: String, frame: String }

  declare readonly tabTargets: HTMLElement[]
  declare readonly urlValue: string
  declare currentValue: string
  declare keptValue: string
  declare readonly hasKeptValue: boolean
  declare readonly frameValue: string

  connect(): void {
    if (document.documentElement.hasAttribute("data-turbo-preview")) return

    this.focusHeadingAfterSwitch()
    if (this.hasKeptValue) this.keep()
  }

  follow(event: Event): void {
    const link = event.currentTarget as HTMLElement
    if (link.getAttribute("aria-current") === "page") return

    switchedTab = true
    if (link.dataset.turboFrame && link.dataset.tab) this.mark(link.dataset.tab)
  }

  arrive(event: Event): void {
    const frame = this.ownFrame(event)
    const arrival = frame?.querySelector<HTMLTemplateElement>("template[data-exchanges-arrival]")
    if (!frame || !arrival) return

    takeFrameAddress(frame)
    document.title = arrival.dataset.title ?? document.title
    this.currentValue = arrival.dataset.exchangesArrival ?? this.currentValue
    this.mark(this.currentValue)
    const bar = arrival.content.firstElementChild
    if (bar) dispatchGameble("gameble:screen-replaced", { bar: document.importNode(bar, true) as HTMLElement })
    arrival.remove()
    this.focusHeadingAfterSwitch()
    this.keep()
  }

  stay(event: Event): void {
    if (!this.ownFrame(event)) return

    switchedTab = false
    this.mark(this.currentValue)
  }

  // A sign-in page or an error page has no such frame: it takes the whole screen.
  leave(event: Event): void {
    if (!this.ownFrame(event)) return

    event.preventDefault()
    const { response, visit } = (event as CustomEvent<MissingFrameDetail>).detail
    visit(response)
  }

  private ownFrame(event: Event): HTMLElement | null {
    const frame = event.target
    return frame instanceof HTMLElement && frame.id === this.frameValue ? frame : null
  }

  private mark(current: string): void {
    for (const tab of this.tabTargets) {
      if (tab.dataset.tab === current) tab.setAttribute("aria-current", "page")
      else tab.removeAttribute("aria-current")
    }
  }

  private focusHeadingAfterSwitch(): void {
    if (!switchedTab) return

    switchedTab = false
    document.querySelector<HTMLElement>("#main h1")?.focus()
  }

  private keep(): void {
    if (this.currentValue === this.keptValue) return

    this.keptValue = this.currentValue
    postJson(this.urlValue, { tab: this.currentValue }, { keepalive: true }).catch(ignoreFailedKeep)
  }
}

function ignoreFailedKeep(): void {
  // The trades tab keeps leading to the previous sub-tab until the next visit posts again.
}

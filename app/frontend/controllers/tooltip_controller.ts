import { autoUpdate, computePosition, flip, offset, shift } from "@floating-ui/dom"
import { Controller } from "@hotwired/stimulus"

const HOST = "[data-tip]"
const GAP_TO_HOST = 8
const GAP_TO_SCREEN_EDGE = 8

export default class extends Controller<HTMLElement> {
  private host: HTMLElement | null = null
  private stopFollowing: () => void = () => undefined

  disconnect(): void {
    this.hide()
  }

  hover(event: PointerEvent): void {
    if (event.pointerType !== "touch") this.show(hostOf(event.target) ?? focusedHost())
  }

  leaveWindow(event: PointerEvent): void {
    if (event.pointerType !== "touch" && event.relatedTarget === null) this.show(focusedHost())
  }

  tap(event: PointerEvent): void {
    if (event.pointerType !== "touch") return
    const host = hostOf(event.target)
    this.show(host === this.host ? null : host)
  }

  focus(): void {
    const host = focusedHost()
    if (host) this.show(host)
  }

  blur(event: FocusEvent): void {
    if (this.host && event.target === this.host) this.hide()
  }

  hide(): void {
    if (!this.host) return
    this.host = null
    this.stopFollowing()
    this.element.hidePopover()
  }

  private show(host: HTMLElement | null): void {
    if (host === this.host) return
    this.hide()
    if (!host?.dataset.tip) return
    this.host = host
    this.element.textContent = host.dataset.tip
    this.element.showPopover()
    this.stopFollowing = autoUpdate(host, this.element, () => void this.place(host))
  }

  private async place(host: HTMLElement): Promise<void> {
    if (!host.checkVisibility()) return this.hide()
    const { x, y } = await computePosition(host, this.element, {
      strategy: "fixed",
      placement: "top",
      middleware: [offset(GAP_TO_HOST), flip({ padding: GAP_TO_SCREEN_EDGE }), shift({ padding: GAP_TO_SCREEN_EDGE })],
    })
    if (host !== this.host) return
    this.element.style.left = `${x}px`
    this.element.style.top = `${y}px`
  }
}

function hostOf(target: EventTarget | null): HTMLElement | null {
  return target instanceof Element ? target.closest<HTMLElement>(HOST) : null
}

function focusedHost(): HTMLElement | null {
  return document.querySelector<HTMLElement>(`${HOST}:focus-visible`)
}

import { autoUpdate, computePosition, flip, offset, shift, type Placement } from "@floating-ui/dom"
import { Controller } from "@hotwired/stimulus"

const HOST = "[data-tip], [data-tip-content]"
const HOVER_ONLY = "data-tip-hover"
const PANEL_CLASS = "tooltip--panel"
const GAP_TO_HOST = 8
const GAP_TO_SCREEN_EDGE = 8

export default class extends Controller<HTMLElement> {
  private host: HTMLElement | null = null
  private stopFollowing: () => void = () => undefined

  disconnect(): void {
    this.hide()
  }

  hover(event: PointerEvent): void {
    if (event.pointerType === "touch") return
    this.show(event.buttons ? null : (hostOf(event.target) ?? focusedHost()))
  }

  leaveWindow(event: PointerEvent): void {
    if (event.pointerType !== "touch" && event.relatedTarget === null) this.show(focusedHost())
  }

  tap(event: PointerEvent): void {
    if (event.pointerType !== "touch") return
    const host = hostOf(event.target)
    this.show(host === this.host || host?.hasAttribute(HOVER_ONLY) ? null : host)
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
    if (!host || !this.fill(host)) return
    this.host = host
    this.element.showPopover()
    this.stopFollowing = autoUpdate(host, this.element, () => void this.place(host))
  }

  private fill(host: HTMLElement): boolean {
    const { tip, tipContent, tipTitle } = host.dataset
    const content = tipContent ? document.getElementById(tipContent) : null
    this.element.classList.toggle(PANEL_CLASS, content !== null)
    this.element.toggleAttribute("data-title", Boolean(tipTitle))
    if (tipTitle) this.element.dataset.title = tipTitle
    if (content) this.element.replaceChildren(...copyOf(content).childNodes)
    else this.element.textContent = tip ?? ""
    return content !== null || Boolean(tip)
  }

  private async place(host: HTMLElement): Promise<void> {
    if (!host.checkVisibility()) return this.hide()
    const { x, y } = await computePosition(host, this.element, {
      strategy: "fixed",
      placement: (host.dataset.tipPlacement as Placement | undefined) ?? "top",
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

function copyOf(content: HTMLElement): Node {
  return (content instanceof HTMLTemplateElement ? content.content : content).cloneNode(true)
}

function focusedHost(): HTMLElement | null {
  return document.querySelector<HTMLElement>(`:is(${HOST}):focus-visible`)
}

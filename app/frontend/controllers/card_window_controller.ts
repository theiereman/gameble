import { Controller } from "@hotwired/stimulus"
import { openDialog } from "../lib/dialog"
import { opensElsewhere } from "../lib/screen"

type MissingFrame = CustomEvent<{ response: Response; visit: (response: Response) => void }>

export default class extends Controller<HTMLDialogElement> {
  static targets = ["frame"]

  declare readonly frameTarget: HTMLElement

  private opener: HTMLElement | null = null
  private screen = ""

  connect(): void {
    if (this.frameTarget.hasAttribute("src")) this.show()
  }

  remember(event: MouseEvent): void {
    const link = event.target instanceof Element ? event.target.closest<HTMLElement>("a[data-turbo-frame]") : null
    if (link?.dataset.turboFrame === this.frameTarget.id && !this.element.contains(link) && !opensElsewhere(event))
      this.opener = link
  }

  open(event: Event): void {
    if (event.target === this.frameTarget && !this.element.open) this.show()
  }

  arrived(event: Event): void {
    if (event.target === this.frameTarget && !this.element.open) this.empty()
  }

  missing(event: Event): void {
    if (event.target !== this.frameTarget) return
    event.preventDefault()
    const { response, visit } = (event as MissingFrame).detail
    this.element.close()
    visit(response)
  }

  failed(event: Event): void {
    if (event.target === this.frameTarget) this.element.close()
  }

  leave(event: CustomEvent<{ url: string }>): void {
    if (this.element.open && event.detail.url !== this.screen) this.element.close()
  }

  closed(event: Event): void {
    if (event.target !== this.element) return
    this.opener = null
    this.empty()
  }

  private show(): void {
    this.screen = location.href
    openDialog(this.element, this.opener ?? document.body)
  }

  private empty(): void {
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren()
  }
}

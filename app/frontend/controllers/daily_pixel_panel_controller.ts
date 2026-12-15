import { Controller } from "@hotwired/stimulus"

type ReloadableFrame = HTMLElement & { reload(): void }

export default class extends Controller<ReloadableFrame> {
  static values = { url: String, dialog: String }

  declare readonly urlValue: string
  declare readonly dialogValue: string

  private dialog: HTMLElement | null = null

  private focusOnLoad = false

  private readonly refresh = (): void => {
    this.focusOnLoad = true
    if (this.element.getAttribute("src")) this.element.reload()
    else this.element.setAttribute("src", this.urlValue)
  }

  connect(): void {
    this.dialog = document.getElementById(this.dialogValue)
    this.dialog?.addEventListener("close", this.refresh)
  }

  restoreFocus(): void {
    if (!this.focusOnLoad) return
    this.focusOnLoad = false
    if (document.activeElement && document.activeElement !== document.body) return
    this.element.querySelector<HTMLElement>("a.hub-linked__link")?.focus()
  }

  disconnect(): void {
    this.dialog?.removeEventListener("close", this.refresh)
  }
}

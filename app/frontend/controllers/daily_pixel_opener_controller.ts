import { Controller } from "@hotwired/stimulus"
import { PHONE_QUERY } from "../lib/breakpoints"
import { openDialog } from "../lib/dialog"

export default class extends Controller<HTMLElement> {
  static values = { dialog: String }

  declare readonly dialogValue: string

  open(event: Event): void {
    const dialog = document.getElementById(this.dialogValue)
    if (!(dialog instanceof HTMLDialogElement) || window.matchMedia(PHONE_QUERY).matches) return
    event.preventDefault()
    openDialog(dialog, this.element)
  }
}

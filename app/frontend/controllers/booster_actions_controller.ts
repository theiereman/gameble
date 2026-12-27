import { Controller } from "@hotwired/stimulus"
import type { Layout, OpenVariant } from "../lib/booster"
import { writeFlag, writeText } from "../lib/dom_writes"
import { writeKeyLabel } from "../lib/key_label"

export type ActionsView = Readonly<{
  open: OpenVariant
  openDisabled: boolean
  busy: boolean
  revealAllDisabled: boolean
  reason: string | null
}>

export default class BoosterActionsController extends Controller<HTMLElement> {
  static targets = ["open", "row", "revealAll", "reason"]

  declare readonly openTarget: HTMLButtonElement
  declare readonly rowTarget: HTMLElement
  declare readonly revealAllTarget: HTMLButtonElement
  declare readonly reasonTarget: HTMLElement

  private busy = false

  get openButton(): HTMLButtonElement {
    return this.openTarget
  }

  render({ open, openDisabled, busy, revealAllDisabled, reason }: ActionsView): void {
    this.busy = busy
    this.openTarget.dataset.open = open
    writeKeyLabel(this.openTarget, this.openTarget.dataset[`${open}Label`] ?? "")
    this.openTarget.disabled = openDisabled
    writeFlag(this.openTarget, "aria-disabled", !openDisabled && busy && open !== "skip")
    this.revealAllTarget.disabled = revealAllDisabled
    this.reasonTarget.hidden = reason === null
    writeText(this.reasonTarget, reason ?? "")
  }

  arrange(layout: Layout): void {
    const phone = layout === "phone"
    const order = phone ? [this.rowTarget, this.reasonTarget] : [this.openTarget, this.rowTarget, this.reasonTarget]
    const row = phone ? [this.openTarget, this.revealAllTarget] : [this.revealAllTarget]
    if (this.inOrder(this.element, order) && this.inOrder(this.rowTarget, row)) return
    this.rowTarget.replaceChildren(...row)
    this.element.replaceChildren(...order)
  }

  open(): void {
    if (this.openTarget.dataset.open === "skip") this.dispatch("skip")
    else if (!this.busy) this.dispatch("open")
  }

  revealAll(): void {
    this.dispatch("reveal")
  }

  private inOrder(parent: Element, children: readonly Element[]): boolean {
    return (
      parent.children.length === children.length && children.every((child, index) => parent.children[index] === child)
    )
  }
}

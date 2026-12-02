import { Controller } from "@hotwired/stimulus"
import { openDialog } from "../lib/dialog"
import { dispatchGameble } from "../lib/events"
import {
  aimWith,
  canShoot,
  choose,
  idle,
  incomingMoveNumber,
  isAiming,
  isStale,
  targetField,
  type Aim,
} from "../lib/duel"

const FRONT = "true"

export default class extends Controller<HTMLElement> {
  static targets = ["face", "banner", "options", "form", "card", "target", "shoot", "details", "sheetBody"]
  static values = { moveNumber: Number, sheet: String }

  declare readonly faceTargets: HTMLElement[]
  declare readonly bannerTarget: HTMLElement
  declare readonly hasOptionsTarget: boolean
  declare readonly optionsTarget: HTMLElement
  declare readonly hasFormTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly cardTarget: HTMLInputElement
  declare readonly targetTarget: HTMLInputElement
  declare readonly shootTarget: HTMLButtonElement
  declare readonly detailsTargets: HTMLTemplateElement[]
  declare readonly sheetBodyTarget: HTMLElement
  declare moveNumberValue: number
  declare sheetValue: string

  private aiming: Aim = idle
  private resting = ""

  connect(): void {
    this.resting = this.bannerTarget.textContent ?? ""
  }

  tap(event: Event): void {
    const face = event.currentTarget as HTMLElement
    const { side, index, front } = face.dataset
    if (!side || !index) return
    if (isAiming(this.aiming) && side === "theirs" && front === FRONT) {
      this.aiming = choose(this.aiming, index)
      this.render()
    } else if (isAiming(this.aiming) && side === "mine") {
      this.aiming = aimWith(index)
      this.render()
    } else {
      this.openDetails(face, side, index)
    }
  }

  aim(event: Event & { params: { card: number } }): void {
    this.sheet()?.close()
    this.aiming = aimWith(String(event.params.card))
    this.render()
  }

  cancel(): void {
    if (!isAiming(this.aiming)) return
    this.aiming = idle
    this.render()
  }

  beforeStream(event: Event): void {
    const stream = (event as CustomEvent<{ newStream: Element }>).detail.newStream
    const incoming = incomingMoveNumber(stream)
    if (incoming !== null && isStale(this.moveNumberValue, incoming)) event.preventDefault()
  }

  private sheet(): HTMLDialogElement | null {
    return document.getElementById(this.sheetValue) as HTMLDialogElement | null
  }

  private openDetails(opener: HTMLElement, side: string, index: string): void {
    const template = this.detailsTargets.find((each) => each.dataset.side === side && each.dataset.index === index)
    const sheet = this.sheet()
    if (!template || !sheet) return
    this.sheetBodyTarget.replaceChildren(template.content.cloneNode(true))
    openDialog(sheet, opener)
    dispatchGameble("gameble:sheet-shown", { shown: true })
    this.sheetBodyTarget.querySelector<HTMLElement>("button")?.focus()
  }

  private option(card: string, target: string): HTMLElement | null {
    if (!this.hasOptionsTarget) return null
    return this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"][data-target="${target}"]`)
  }

  private render(): void {
    const { card, target } = this.aiming
    for (const face of this.faceTargets) this.renderFace(face)
    this.bannerTarget.textContent = this.bannerText()
    if (!this.hasFormTarget) return
    this.formTarget.hidden = !isAiming(this.aiming)
    this.cardTarget.value = card ?? ""
    this.targetTarget.value = targetField(target)
    this.shootTarget.disabled = !canShoot(this.aiming)
    const chosen = card !== null && target !== null ? this.option(card, target) : null
    this.shootTarget.textContent =
      chosen?.dataset.shoot ?? this.shootTarget.dataset.rest ?? this.shootTarget.textContent
  }

  private renderFace(face: HTMLElement): void {
    const { side, index, front } = face.dataset
    const aimed = this.aiming.card !== null
    const shooter = aimed && side === "mine" && index === this.aiming.card
    const targetable = aimed && side === "theirs" && front === FRONT
    const figure = face.querySelector<HTMLElement>("[data-duel-target=figure]")
    face.toggleAttribute("data-shooter", shooter)
    face.toggleAttribute("data-locked", targetable && index === this.aiming.target)
    face.toggleAttribute("data-targetable", targetable)
    if (!figure) return
    const shown = targetable && this.aiming.card !== null ? this.option(this.aiming.card, index ?? "") : null
    figure.hidden = shown === null
    figure.textContent = shown?.dataset.short ?? ""
  }

  private bannerText(): string {
    const { card, target } = this.aiming
    if (card === null) return this.resting
    const chosen = target === null ? null : this.option(card, target)
    if (chosen) return chosen.dataset.line ?? this.resting
    const any = this.hasOptionsTarget ? this.optionsTarget.querySelector<HTMLElement>(`li[data-card="${card}"]`) : null
    return any?.dataset.aiming ?? this.resting
  }
}

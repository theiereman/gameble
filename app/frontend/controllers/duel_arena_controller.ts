import { Controller } from "@hotwired/stimulus"
import { affordable, cardOn, energyLeft, place, planFor, refusal, slotOf, unplace, type Plan } from "../lib/duel_arena"

export default class extends Controller<HTMLElement> {
  static targets = [
    "handCard",
    "slot",
    "energy",
    "endButton",
    "form",
    "cardInput",
    "slotInput",
    "detail",
    "dialog",
    "dialogBody",
    "announce",
    "fan",
  ]

  static values = {
    energy: Number,
    most: Number,
    open: Boolean,
    placedText: String,
    removedText: String,
    expensiveText: String,
  }

  declare readonly handCardTargets: HTMLButtonElement[]
  declare readonly slotTargets: HTMLElement[]
  declare readonly energyTarget: HTMLElement
  declare readonly hasEnergyTarget: boolean
  declare readonly endButtonTarget: HTMLButtonElement
  declare readonly hasEndButtonTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly cardInputTargets: HTMLInputElement[]
  declare readonly slotInputTargets: HTMLInputElement[]
  declare readonly detailTargets: HTMLTemplateElement[]
  declare readonly dialogTarget: HTMLDialogElement
  declare readonly dialogBodyTarget: HTMLElement
  declare readonly announceTarget: HTMLElement
  declare readonly fanTarget: HTMLElement
  declare readonly hasFanTarget: boolean
  declare energyValue: number
  declare mostValue: number
  declare openValue: boolean
  declare placedTextValue: string
  declare removedTextValue: string
  declare expensiveTextValue: string

  private plan: Plan = planFor(0, 0)
  private selected: HTMLButtonElement | null = null

  connect(): void {
    this.plan = planFor(this.energyValue, this.mostValue)
    this.paint()
  }

  selectCard(event: Event): void {
    const card = event.currentTarget as HTMLButtonElement
    if (!this.openValue) return this.showDetail(event)
    if (slotOf(this.plan, this.indexOf(card)) !== undefined) return this.takeBack(card)
    this.choose(this.selected === card ? null : card)
  }

  placeOnSlot(event: Event): void {
    const slot = event.currentTarget as HTMLElement
    const placed = cardOn(this.plan, this.slotNumber(slot))
    if (placed !== undefined && !this.selected) return
    if (this.selected) this.put(this.selected, slot)
  }

  dragStart(event: DragEvent): void {
    const card = event.currentTarget as HTMLButtonElement
    if (!this.openValue || !event.dataTransfer) return event.preventDefault()
    event.dataTransfer.setData("text/plain", String(this.indexOf(card)))
    event.dataTransfer.effectAllowed = "move"
    this.choose(card)
  }

  allowDrop(event: DragEvent): void {
    if (this.openValue && this.selected) event.preventDefault()
  }

  drop(event: DragEvent): void {
    event.preventDefault()
    if (this.selected) this.put(this.selected, event.currentTarget as HTMLElement)
  }

  endTurn(): void {
    if (!this.openValue) return
    this.plan.picks.forEach((pick, order) => {
      this.fill(this.cardInputTargets[order], pick.index)
      this.fill(this.slotInputTargets[order], pick.slot)
    })
    if (this.hasEndButtonTarget) this.endButtonTarget.disabled = true
    this.formTarget.requestSubmit()
  }

  showDetail(event: Event): void {
    const key = (event.currentTarget as HTMLElement).dataset.detailKey
    const detail = this.detailTargets.find((template) => template.dataset.key === key)
    if (!detail) return
    this.dialogBodyTarget.replaceChildren(detail.content.cloneNode(true))
    this.dialogTarget.showModal()
  }

  closeDetail(event: Event): void {
    if (
      event.target === this.dialogTarget ||
      event.type !== "click" ||
      !this.dialogBodyTarget.contains(event.target as Node)
    ) {
      this.dialogTarget.close()
    }
  }

  escape(event: KeyboardEvent): void {
    if (event.key === "Escape" && !this.dialogTarget.open) this.choose(null)
  }

  private put(card: HTMLButtonElement, slot: HTMLElement): void {
    const pick = { index: this.indexOf(card), slot: this.slotNumber(slot), cost: Number(card.dataset.cost) }
    const refused = refusal(this.plan, pick, this.openSlots())
    if (refused) {
      if (refused === "too_expensive") this.say(this.expensiveTextValue)
      return
    }
    this.plan = place(this.plan, pick, this.openSlots())
    slot.append(card)
    this.say(this.sentence(this.placedTextValue, card, pick.slot))
    this.choose(null)
  }

  private takeBack(card: HTMLButtonElement): void {
    this.plan = unplace(this.plan, this.indexOf(card))
    if (this.hasFanTarget) this.fanTarget.append(card)
    this.say(this.sentence(this.removedTextValue, card))
    this.choose(null)
  }

  private choose(card: HTMLButtonElement | null): void {
    this.selected = card
    this.paint()
  }

  private paint(): void {
    const left = energyLeft(this.plan)
    if (this.hasEnergyTarget) this.energyTarget.textContent = String(left)
    for (const card of this.handCardTargets) {
      const index = this.indexOf(card)
      const placed = slotOf(this.plan, index) !== undefined
      card.setAttribute("aria-pressed", String(card === this.selected))
      card.classList.toggle("arena-hand__card--placed", placed)
      card.classList.toggle(
        "arena-hand__card--dear",
        !placed && !affordable(this.plan, Number(card.dataset.cost), index),
      )
    }
    for (const slot of this.slotTargets) {
      const taken = cardOn(this.plan, this.slotNumber(slot)) !== undefined
      slot.classList.toggle("arena-slot--planned", taken)
      slot.classList.toggle("arena-slot--aimed", !!this.selected && slot.dataset.open === "true" && !taken)
    }
    if (this.hasFanTarget)
      this.fanTarget.dataset.count = String(
        this.fanTarget.querySelectorAll(".arena-hand__card, .arena-hand__committed").length,
      )
  }

  private openSlots(): Set<number> {
    return new Set(this.slotTargets.filter((slot) => slot.dataset.open === "true").map((slot) => this.slotNumber(slot)))
  }

  private fill(input: HTMLInputElement | undefined, value: number): void {
    if (!input) return
    input.value = String(value)
    input.disabled = false
  }

  private sentence(text: string, card: HTMLButtonElement, slot?: number): string {
    const title = card.dataset.title ?? ""
    return text.replace("%{title}", title).replace("%{slot}", String((slot ?? 0) + 1))
  }

  private say(text: string): void {
    this.announceTarget.textContent = text
  }

  private indexOf(card: HTMLElement): number {
    return Number(card.dataset.index)
  }

  private slotNumber(slot: HTMLElement): number {
    return Number(slot.dataset.slot)
  }
}

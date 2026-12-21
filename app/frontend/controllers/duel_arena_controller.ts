import { Controller } from "@hotwired/stimulus"
import { affordable, cardOn, energyLeft, place, planFor, refusal, slotOf, unplace, type Plan } from "../lib/duel_arena"
import { CardDrag, glide } from "../lib/duel_arena_drag"
import { barState, TurnStage, type BarState } from "../lib/duel_arena_stage"

type SeenTurn = { turn: number; bar: BarState | undefined; from?: BarState; startedAt?: number; length?: number }

const seenTurns = new Map<string, SeenTurn>()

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
    token: String,
    turn: Number,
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
  declare tokenValue: string
  declare turnValue: number
  declare energyValue: number
  declare mostValue: number
  declare openValue: boolean
  declare placedTextValue: string
  declare removedTextValue: string
  declare expensiveTextValue: string

  private plan: Plan = planFor(0, 0)
  private selected: HTMLButtonElement | null = null
  private drag: CardDrag | null = null
  private stage: TurnStage | null = null

  connect(): void {
    this.plan = planFor(this.energyValue, this.mostValue)
    this.paint()
    document.addEventListener("turbo:before-stream-render", this.holdWhilePlaying)
    this.replayNewTurn()
  }

  disconnect(): void {
    document.removeEventListener("turbo:before-stream-render", this.holdWhilePlaying)
    this.drag?.cancel()
    this.stage?.finish()
  }

  // The same board can arrive again while a turn plays back (the answer to the post, then the broadcast); it waits, then morphs in.
  private holdWhilePlaying = (event: Event): void => {
    const stream = event.target as Element
    const detail = (event as CustomEvent<{ render: (stream: Element) => Promise<void> }>).detail
    const stage = this.stage
    if (!stage?.playing || stream.getAttribute("target") !== this.element.id || !detail?.render) return
    const render = detail.render
    detail.render = async (streamed) => {
      await stage.done
      const next = (streamed as Element & { templateContent?: DocumentFragment }).templateContent?.firstElementChild
      if (next && this.sameTurn(next)) this.morphInto(next)
      else await render(streamed)
    }
  }

  private sameTurn(next: Element): boolean {
    return next.getAttribute("data-duel-arena-turn-value") === String(this.turnValue)
  }

  // Replacing the board again would redraw every card art for a frame; the turn already played back stays played.
  private morphInto(next: Element): void {
    const unlocked = [...this.element.querySelectorAll(".arena-slot--unlocked")].map((slot) =>
      slot.getAttribute("data-slot"),
    )
    window.Turbo.morphElements(this.element, next)
    this.element.classList.add("arena--replayed")
    for (const slot of this.element.querySelectorAll<HTMLElement>(".arena-slot[data-opening]"))
      if (unlocked.includes(slot.dataset.slot ?? null)) slot.classList.add("arena-slot--unlocked")
  }

  selectCard(event: Event): void {
    const card = event.currentTarget as HTMLButtonElement
    if (this.drag?.moved) return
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

  grab(event: PointerEvent): void {
    if (!this.openValue || event.button !== 0) return
    this.drag?.cancel()
    this.drag = new CardDrag(event, {
      lift: (card) => this.choose(card as HTMLButtonElement),
      aim: (point) => this.aim(point),
      drop: (card, point) => this.dropAt(card as HTMLButtonElement, point),
    })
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

  private replayNewTurn(): void {
    const previous = seenTurns.get(this.tokenValue)
    const seen: SeenTurn = { turn: this.turnValue, bar: barState(this.element) }
    seenTurns.set(this.tokenValue, seen)
    if (!previous || window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return
    if (this.turnValue > previous.turn) return this.replay(seen, previous.bar, 0)
    if (this.turnValue !== previous.turn || !previous.length) return
    const elapsed = Date.now() - (previous.startedAt ?? 0)
    if (elapsed < previous.length) return this.replay(seen, previous.from, elapsed)
    Object.assign(seen, { from: previous.from, startedAt: previous.startedAt, length: previous.length })
    this.element.classList.add("arena--replayed")
  }

  private replay(seen: SeenTurn, from: BarState | undefined, elapsed: number): void {
    this.stage = new TurnStage(this.element, from)
    Object.assign(seen, { from, startedAt: Date.now() - elapsed, length: this.stage.play(elapsed) })
  }

  private aim(point: { x: number; y: number }): void {
    const target = this.slotAt(point)
    for (const slot of this.slotTargets) slot.classList.toggle("arena-slot--hovered", slot === target)
  }

  private dropAt(card: HTMLButtonElement, point: { x: number; y: number }): void {
    this.aim({ x: -1, y: -1 })
    const slot = this.slotAt(point)
    const placed = slotOf(this.plan, this.indexOf(card)) !== undefined
    glide(card, () => {
      if (slot) this.put(card, slot)
      else if (placed && this.overHand(point)) this.takeBack(card)
      else this.choose(null)
    })
  }

  private slotAt(point: { x: number; y: number }): HTMLElement | undefined {
    const hit = document.elementFromPoint?.(point.x, point.y)
    return this.slotTargets.find((slot) => slot.dataset.open === "true" && hit && slot.contains(hit))
  }

  private overHand(point: { x: number; y: number }): boolean {
    if (!this.hasFanTarget) return false
    const box = this.formTarget.getBoundingClientRect()
    return point.y >= box.top
  }

  private put(card: HTMLButtonElement, slot: HTMLElement): void {
    const pick = { index: this.indexOf(card), slot: this.slotNumber(slot), cost: Number(card.dataset.cost) }
    const refused = refusal(this.plan, pick, this.openSlots())
    if (refused) {
      if (refused === "too_expensive") this.say(this.expensiveTextValue)
      this.choose(null)
      card.animate?.([{ translate: "0" }, { translate: "-6px" }, { translate: "6px" }, { translate: "0" }], 260)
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
      const payable = affordable(this.plan, Number(card.dataset.cost), index)
      card.classList.toggle("arena-hand__card--dear", !placed && !payable)
      card.classList.toggle("arena-hand__card--playable", this.openValue && !placed && payable)
    }
    for (const slot of this.slotTargets) {
      const taken = cardOn(this.plan, this.slotNumber(slot)) !== undefined
      slot.classList.toggle("arena-slot--planned", taken)
      slot.classList.toggle("arena-slot--aimed", !!this.selected && slot.dataset.open === "true" && !taken)
    }
    if (this.hasFanTarget)
      this.fanTarget.dataset.count = String(this.fanTarget.querySelectorAll(".arena-hand__card").length)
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

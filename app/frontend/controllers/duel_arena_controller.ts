import { Controller } from "@hotwired/stimulus"
import {
  affordable,
  canStillPlay,
  cardOn,
  energyLeft,
  place,
  planFor,
  refusal,
  slotOf,
  unplace,
  type Plan,
} from "../lib/duel_arena"
import { DEALT, DRAWN, keepPlaybackMarks, playOnce } from "../lib/duel_arena_arrivals"
import { CardDrag, DRAGGING, glide } from "../lib/duel_arena_drag"
import { BoardEffects } from "../lib/duel_arena_effects"
import { TurnStage } from "../lib/duel_arena_stage"
import { leadState, type LeadState } from "../lib/duel_arena_track"
import { motionReduced } from "../lib/motion"
import { cloneContent } from "../lib/templates"

type EndTurnPrompt = { allows(): Promise<boolean>; withdraw(): void }

type Guide = {
  readonly leads: boolean
  allows(card: number, slot: number): boolean
  allowsEnd(): boolean
  follow(): void
}

type DetailSheet = { element: HTMLElement; bodyTarget: HTMLElement; open(opener: HTMLElement): void }

type SeenTurn = { turn: number; lead: LeadState | undefined; from?: LeadState; startedAt?: number; length?: number }

const GRAIN_WAITS_MS = 400

const seenTurns = new Map<string, SeenTurn>()

export default class extends Controller<HTMLElement> {
  static targets = [
    "handCard",
    "slot",
    "energy",
    "pip",
    "endButton",
    "form",
    "cardInput",
    "slotInput",
    "detail",
    "announce",
    "fan",
  ]

  static outlets = ["bottom-sheet", "end-turn-prompt", "duel-guide"]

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
  declare readonly pipTargets: HTMLElement[]
  declare readonly endButtonTarget: HTMLButtonElement
  declare readonly hasEndButtonTarget: boolean
  declare readonly formTarget: HTMLFormElement
  declare readonly cardInputTargets: HTMLInputElement[]
  declare readonly slotInputTargets: HTMLInputElement[]
  declare readonly detailTargets: HTMLTemplateElement[]
  declare readonly bottomSheetOutlet: DetailSheet
  declare readonly hasBottomSheetOutlet: boolean
  declare readonly endTurnPromptOutlet: EndTurnPrompt
  declare readonly hasEndTurnPromptOutlet: boolean
  declare readonly duelGuideOutlet: Guide
  declare readonly hasDuelGuideOutlet: boolean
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
  private effects!: BoardEffects

  connect(): void {
    document.addEventListener("turbo:before-stream-render", this.morphBoard)
    this.effects = new BoardEffects(this.element)
    this.start()
    window.setTimeout(() => this.effects.prepare(), GRAIN_WAITS_MS)
  }

  disconnect(): void {
    document.removeEventListener("turbo:before-stream-render", this.morphBoard)
    this.drag?.cancel()
    this.stage?.finish()
    this.effects.clear()
  }

  duelGuideOutletConnected(guide: Guide): void {
    guide.follow()
  }

  private start(): void {
    this.selected = null
    this.plan = planFor(this.energyValue, this.mostValue)
    this.paint()
    if (this.element.classList.contains("arena--opening")) {
      if (!seenTurns.has(this.tokenValue)) this.dealOpeningHand()
      this.element.classList.add("arena--replayed")
    }
    this.replayNewTurn()
  }

  private dealOpeningHand(): void {
    this.handCardTargets.forEach((card) => {
      playOnce(card, DEALT)
    })
  }

  // The board arrives up to three times a turn (the answer to the post, then the broadcasts). Replacing it would
  // rebuild every card and redraw its art for a few frames; it is morphed in instead, once any playback has ended.
  private morphBoard = (event: Event): void => {
    const stream = event.target as Element
    const detail = (event as CustomEvent<{ render: (stream: Element) => Promise<void> }>).detail
    if (
      stream.getAttribute("target") !== this.element.id ||
      stream.getAttribute("action") !== "replace" ||
      !detail?.render
    )
      return
    const render = detail.render
    const stage = this.stage
    detail.render = async (streamed) => {
      if (stage?.playing) await stage.done
      const next = (streamed as Element & { templateContent?: DocumentFragment }).templateContent?.firstElementChild
      if (next?.id === this.element.id && this.element.isConnected) this.morphInto(next)
      else await render(streamed)
    }
  }

  private morphInto(next: Element): void {
    const turn = this.turnValue
    const held = new Set(this.handCardTargets.map((card) => card.dataset.index))
    const restoreMarks = keepPlaybackMarks(this.element)
    this.drag?.cancel()
    window.Turbo.morphElements(this.element, next)
    if (this.turnValue !== turn) {
      if (this.hasEndTurnPromptOutlet) this.endTurnPromptOutlet.withdraw()
      for (const card of this.handCardTargets) if (!held.has(card.dataset.index)) playOnce(card, DRAWN)
      return this.start()
    }
    this.selected = null
    this.layAgain(this.plan.picks)
    this.paint()
    this.element.classList.add("arena--replayed")
    restoreMarks()
  }

  private layAgain(picks: Plan["picks"]): void {
    this.plan = planFor(this.energyValue, this.mostValue)
    if (!this.openValue) return
    for (const pick of picks) {
      const card = this.handCardTargets.find((held) => this.indexOf(held) === pick.index)
      const slot = this.slotTargets.find((open) => this.slotNumber(open) === pick.slot)
      if (!card || !slot || refusal(this.plan, pick, this.openSlots())) continue
      this.plan = place(this.plan, pick, this.openSlots())
      slot.append(card)
    }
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
    if (!this.openValue || (this.guide && !this.guide.allowsEnd())) return
    if (this.guide?.leads || !this.canStillPlay || !this.hasEndTurnPromptOutlet) return this.sendTurn()
    const turn = this.turnValue
    void this.endTurnPromptOutlet.allows().then((allowed) => {
      if (allowed && this.openValue && this.turnValue === turn) this.sendTurn()
    })
  }

  private sendTurn(): void {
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
    if (!detail || !this.hasBottomSheetOutlet) return
    const sheet = this.bottomSheetOutlet
    sheet.element.querySelector(".modal__title")!.textContent = detail.dataset.title ?? ""
    sheet.bodyTarget.replaceChildren(cloneContent(detail))
    sheet.open(event.currentTarget as HTMLElement)
  }

  escape(event: KeyboardEvent): void {
    if (event.key === "Escape" && !document.querySelector("dialog[open]")) this.choose(null)
  }

  private replayNewTurn(): void {
    const previous = seenTurns.get(this.tokenValue)
    const seen: SeenTurn = { turn: this.turnValue, lead: leadState(this.element) }
    seenTurns.set(this.tokenValue, seen)
    if (!previous || motionReduced()) return
    if (this.turnValue > previous.turn) return this.replay(seen, previous.lead, 0)
    if (this.turnValue !== previous.turn || !previous.length) return
    const elapsed = Date.now() - (previous.startedAt ?? 0)
    if (elapsed < previous.length) return this.replay(seen, previous.from, elapsed)
    Object.assign(seen, { from: previous.from, startedAt: previous.startedAt, length: previous.length })
    this.element.classList.add("arena--replayed")
  }

  private replay(seen: SeenTurn, from: LeadState | undefined, elapsed: number): void {
    this.stage = new TurnStage(this.element, from, this.effects)
    void this.stage.done.then(() => this.guide?.follow())
    Object.assign(seen, { from, startedAt: Date.now() - elapsed, length: this.stage.play(elapsed) })
    this.guide?.follow()
  }

  private aim(point: { x: number; y: number }): void {
    const target = this.slotAt(point)
    for (const slot of this.slotTargets) slot.classList.toggle("arena-slot--hovered", slot === target)
  }

  private dropAt(card: HTMLButtonElement, point: { x: number; y: number }): void {
    this.aim({ x: -1, y: -1 })
    const slot = this.slotAt(point)
    const placed = slotOf(this.plan, this.indexOf(card)) !== undefined
    if (slot) return this.put(card, slot)
    glide(card, () => {
      if (placed && this.overHand(point)) this.takeBack(card)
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
    if (refused || this.guide?.allows(pick.index, pick.slot) === false) {
      if (refused === "too_expensive") this.say(this.expensiveTextValue)
      if (card.classList.contains(DRAGGING)) return glide(card, () => this.choose(null))
      this.choose(null)
      card.animate?.([{ translate: "0" }, { translate: "-6px" }, { translate: "6px" }, { translate: "0" }], 260)
      return
    }
    this.plan = place(this.plan, pick, this.openSlots())
    glide(card, () => slot.append(card), {
      leaves: () => this.effects.darken(card),
      lands: () => slot.contains(card) && this.effects.slam(slot),
    })
    this.say(this.sentence(this.placedTextValue, card, pick.slot))
    this.choose(null)
  }

  private takeBack(card: HTMLButtonElement): void {
    if (this.guide?.leads) return this.choose(null)
    this.plan = unplace(this.plan, this.indexOf(card))
    this.effects.light(card)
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
    if (this.hasEnergyTarget) this.paintEnergy(left)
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
    this.paintEndButton()
    this.guide?.follow()
    if (this.hasFanTarget)
      this.fanTarget.dataset.count = String(this.fanTarget.querySelectorAll(".arena-hand__card").length)
  }

  private paintEnergy(left: number): void {
    this.energyTarget.textContent = String(left)
    this.pipTargets.forEach((pip, at) => {
      pip.classList.toggle("arena-energy__pip--left", at < left)
      pip.classList.toggle("arena-energy__pip--spent", at >= left && at < this.energyValue)
    })
  }

  private paintEndButton(): void {
    if (!this.hasEndButtonTarget) return
    this.endButtonTarget.classList.toggle("arena-console__end--early", this.canStillPlay)
  }

  private get guide(): Guide | null {
    return this.hasDuelGuideOutlet ? this.duelGuideOutlet : null
  }

  private get canStillPlay(): boolean {
    const hand = this.handCardTargets.map((card) => ({ index: this.indexOf(card), cost: Number(card.dataset.cost) }))
    return canStillPlay(this.plan, hand, this.openSlots())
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

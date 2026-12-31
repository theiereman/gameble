import { Controller } from "@hotwired/stimulus"
import {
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
import { paintHand, paintPips, paintSlots } from "../lib/duel_arena_paint"
import { LongPress } from "../lib/duel_arena_press"
import { fillPicks, keepBoard, sendFailed } from "../lib/duel_arena_send"
import { BoardStreams } from "../lib/duel_arena_stream"
import { dispatchGameble } from "../lib/events"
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
    sendFailedText: String,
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
  declare sendFailedTextValue: string

  private plan: Plan = planFor(0, 0)
  private selected: HTMLButtonElement | null = null
  private drag: CardDrag | null = null
  private press: LongPress | null = null
  private stage: TurnStage | null = null
  private streams!: BoardStreams
  private effects!: BoardEffects

  connect(): void {
    this.streams = new BoardStreams(
      this.element,
      async () => (this.stage?.playing ? this.stage.done : undefined),
      (next) => this.morphInto(next),
    )
    document.addEventListener("turbo:before-stream-render", this.streams.receive)
    this.effects = new BoardEffects(this.element)
    this.start()
    window.setTimeout(() => this.effects.prepare(), GRAIN_WAITS_MS)
  }

  disconnect(): void {
    document.removeEventListener("turbo:before-stream-render", this.streams.receive)
    this.drag?.cancel()
    this.press?.cancel()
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

  private morphInto(next: Element): void {
    const turn = this.turnValue
    const held = new Set(this.handCardTargets.map((card) => card.dataset.index))
    const restoreMarks = keepPlaybackMarks(this.element)
    this.drag?.cancel()
    this.press?.cancel()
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
    this.stage?.reopenResult()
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
    if (this.drag?.moved || ((event as MouseEvent).detail !== 0 && this.press?.held)) return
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
    this.press?.cancel()
    this.press = null
    if (!this.openValue || event.button !== 0) return
    const card = event.currentTarget as HTMLElement
    this.drag?.cancel()
    this.drag = new CardDrag(event, {
      lift: (card) => this.choose(card as HTMLButtonElement),
      aim: (point) => this.aim(point),
      drop: (card, point) => this.dropAt(card as HTMLButtonElement, point),
    })
    this.press = new LongPress(event, () => {
      this.drag?.cancel()
      this.openDetail(card)
    })
  }

  holdDetail(event: Event): void {
    if (this.press?.held) return
    this.press?.hold()
    this.drag?.cancel()
    this.showDetail(event)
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
    fillPicks(this.cardInputTargets, this.slotInputTargets, this.plan.picks)
    if (this.hasEndButtonTarget) this.endButtonTarget.disabled = true
    this.formTarget.requestSubmit()
  }

  turnAnswered(event: Event): void {
    keepBoard(event)
  }

  turnSent(event: Event): void {
    if (!sendFailed(event)) return
    if (this.hasEndButtonTarget) this.endButtonTarget.disabled = false
    dispatchGameble("gameble:toast", { message: this.sendFailedTextValue, tone: "alert" })
  }

  showDetail(event: Event): void {
    this.openDetail(event.currentTarget as HTMLElement)
  }

  private openDetail(opener: HTMLElement): void {
    const key = opener.dataset.detailKey
    const detail = this.detailTargets.find((template) => template.dataset.key === key)
    if (!detail || !this.hasBottomSheetOutlet) return
    const sheet = this.bottomSheetOutlet
    sheet.element.querySelector(".modal__title")!.textContent = detail.dataset.title ?? ""
    sheet.bodyTarget.replaceChildren(cloneContent(detail))
    sheet.open(opener)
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
    const focused = document.activeElement === card || slot.contains(document.activeElement)
    glide(card, () => slot.append(card), {
      leaves: () => this.effects.darken(card),
      lands: () => slot.contains(card) && this.effects.slam(slot),
    })
    if (focused) card.focus({ preventScroll: true })
    this.say(this.sentence(this.placedTextValue, card, pick.slot))
    this.choose(null)
  }

  private takeBack(card: HTMLButtonElement): void {
    if (this.guide?.leads) return this.choose(null)
    this.plan = unplace(this.plan, this.indexOf(card))
    this.effects.light(card)
    const focused = document.activeElement === card
    if (this.hasFanTarget) this.fanTarget.append(card)
    if (focused) card.focus({ preventScroll: true })
    this.say(this.sentence(this.removedTextValue, card))
    this.choose(null)
  }

  private choose(card: HTMLButtonElement | null): void {
    this.selected = card
    this.paint()
  }

  private paint(): void {
    this.paintEnergy()
    paintHand(this.handCardTargets, this.plan, this.selected, this.openValue)
    paintSlots(this.slotTargets, this.plan, !!this.selected)
    this.paintEndButton()
    this.guide?.follow()
    if (this.hasFanTarget)
      this.fanTarget.dataset.count = String(this.fanTarget.querySelectorAll(".arena-hand__card").length)
  }

  private paintEnergy(): void {
    if (!this.hasEnergyTarget) return
    const left = energyLeft(this.plan)
    this.energyTarget.textContent = String(left)
    paintPips(this.pipTargets, left, this.energyValue)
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

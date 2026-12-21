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
import { CardDrag, glide } from "../lib/duel_arena_drag"
import { barState, TurnStage, type BarState } from "../lib/duel_arena_stage"
import { cloneContent } from "../lib/templates"

type EndTurnPrompt = { allows(): Promise<boolean>; withdraw(): void }

type DetailSheet = { element: HTMLElement; bodyTarget: HTMLElement; open(opener: HTMLElement): void }

type SeenTurn = { turn: number; bar: BarState | undefined; from?: BarState; startedAt?: number; length?: number }

const seenTurns = new Map<string, SeenTurn>()

const DRAWN = "arena-hand__card--drawn"
const DEALT = "arena-hand__card--dealt"
const ARRIVALS = [DRAWN, DEALT]
const PLAYBACK_MARKS = ["arena-slot--unlocked", ...ARRIVALS]

// A card's arrival plays once: left on, it would play again whenever the card moves to a slot.
function playOnce(card: HTMLElement, arrival: string): void {
  leaveFromPile(card)
  card.classList.add(arrival)
  const played = (event: AnimationEvent) => {
    if (event.target !== card) return
    card.classList.remove(arrival)
    card.removeEventListener("animationend", played)
  }
  card.addEventListener("animationend", played)
}

// A card drawn or dealt sets off from the player's own pile.
function leaveFromPile(card: HTMLElement): void {
  const pile = card.closest(".arena")?.querySelector(".arena-pile--mine .arena-pile__summary")?.getBoundingClientRect()
  if (!pile) return
  const at = card.getBoundingClientRect()
  card.style.setProperty("--from-x", `${pile.left + pile.width / 2 - (at.left + at.width / 2)}px`)
  card.style.setProperty("--from-y", `${pile.top + pile.height / 2 - (at.top + at.height / 2)}px`)
}

function placeOf(element: HTMLElement): string {
  const { index, side, slot } = element.dataset
  return index ? `.arena-hand__card[data-index="${index}"]` : `.arena-slot[data-side="${side}"][data-slot="${slot}"]`
}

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
    "announce",
    "fan",
  ]

  static outlets = ["bottom-sheet", "end-turn-prompt"]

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
  declare readonly bottomSheetOutlet: DetailSheet
  declare readonly hasBottomSheetOutlet: boolean
  declare readonly endTurnPromptOutlet: EndTurnPrompt
  declare readonly hasEndTurnPromptOutlet: boolean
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
    document.addEventListener("turbo:before-stream-render", this.morphBoard)
    this.start()
  }

  disconnect(): void {
    document.removeEventListener("turbo:before-stream-render", this.morphBoard)
    this.drag?.cancel()
    this.stage?.finish()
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
    const restoreMarks = this.keepPlaybackMarks()
    this.drag?.cancel()
    window.Turbo.morphElements(this.element, next)
    if (this.turnValue !== turn) {
      if (this.hasEndTurnPromptOutlet) this.endTurnPromptOutlet.withdraw()
      for (const card of this.handCardTargets) if (!held.has(card.dataset.index)) playOnce(card, DRAWN)
      return this.start()
    }
    this.selected = null
    this.plan = planFor(this.energyValue, this.mostValue)
    this.paint()
    this.element.classList.add("arena--replayed")
    restoreMarks()
  }

  // The marks a playback leaves (slots it unlocked, cards it drew or dealt) outlive a morph of the same turn, and an
  // arrival still moving carries on from where it was.
  private keepPlaybackMarks(): () => void {
    const kept = PLAYBACK_MARKS.flatMap((mark) =>
      [...this.element.querySelectorAll<HTMLElement>(`.${mark}`)].map((element) => ({
        mark,
        at: placeOf(element),
        played: element.getAnimations?.()[0]?.currentTime ?? null,
      })),
    )
    return () =>
      kept.forEach(({ mark, at, played }) => {
        const element = this.element.querySelector<HTMLElement>(at)
        if (!element || !ARRIVALS.includes(mark)) return element?.classList.add(mark)
        playOnce(element, mark)
        if (played !== null) element.getAnimations?.().forEach((animation) => (animation.currentTime = played))
      })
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
    if (!this.canStillPlay || !this.hasEndTurnPromptOutlet) return this.sendTurn()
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
    this.paintEndButton()
    if (this.hasFanTarget)
      this.fanTarget.dataset.count = String(this.fanTarget.querySelectorAll(".arena-hand__card").length)
  }

  private paintEndButton(): void {
    if (!this.hasEndButtonTarget) return
    this.endButtonTarget.classList.toggle("button--beta", this.canStillPlay)
    this.endButtonTarget.classList.toggle("button--primary", !this.canStillPlay)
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

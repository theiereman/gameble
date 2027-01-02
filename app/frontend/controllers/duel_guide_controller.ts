import { Controller } from "@hotwired/stimulus"
import { placeBubble, type Box } from "../lib/bubble_place"
import { boxOf } from "../lib/duel_arena_turned"

const LIT = "guideLit"
const IN_SIGHT = ".arena-energy, .arena-console__end, .arena-hand__card, .arena-slot__card"

function boxWithin(origin: Box, element: Element): Box {
  const { left, top, width, height } = boxOf(element)
  return { left: left - origin.left, top: top - origin.top, width, height }
}

// The explanations of a guided duel's turn, one at a time beside what each is about. While one is up the board plays only
// the move it asks for; once all are read the player plays as they like.
export default class extends Controller<HTMLElement> {
  static targets = ["step"]
  static values = { turn: Number }

  declare readonly stepTargets: HTMLElement[]
  declare turnValue: number

  private board!: HTMLElement
  private turn = 0
  private index = 0

  // The board reaches this controller as its outlet before connect has run.
  initialize(): void {
    this.board = this.element.closest<HTMLElement>(".arena")!
  }

  connect(): void {
    window.addEventListener("resize", this.place)
  }

  disconnect(): void {
    window.removeEventListener("resize", this.place)
    this.light([])
  }

  follow(): void {
    if (this.turn !== this.turnValue) this.index = 0
    this.turn = this.turnValue
    const undone = this.stepTargets.findIndex((step, at) => at < this.index && this.awaitsCard(step))
    if (undone >= 0) this.index = undone
    while (this.current?.dataset.act === "play" && !this.awaitsCard(this.current)) this.index += 1
    this.show()
  }

  next(): void {
    this.index += 1
    this.follow()
  }

  get leads(): boolean {
    return this.current !== undefined
  }

  allows(card: number, slot: number): boolean {
    const step = this.current
    if (!step) return true
    const asked =
      step.dataset.act === "play" && Number(step.dataset.card) === card && Number(step.dataset.slot) === slot
    if (!asked) this.nudge()
    return asked
  }

  allowsEnd(): boolean {
    const asked = !this.current || this.current.dataset.act === "end"
    if (!asked) this.nudge()
    return asked
  }

  private show(): void {
    const shown = this.board.classList.contains("arena--replay") ? undefined : this.current
    this.element.hidden = !shown
    this.stepTargets.forEach((step) => (step.hidden = step !== shown))
    if (shown) this.board.dataset.guideAct = shown.dataset.act
    else delete this.board.dataset.guideAct
    const lit = shown ? this.pointedAt(shown) : []
    this.light(lit)
    this.place()
    const moving = lit.flatMap(
      (element) => element.getAnimations?.().filter(({ playState }) => playState === "running") ?? [],
    )
    const landings = moving.filter((animation) => animation.effect?.getComputedTiming().iterations === 1)
    if (landings.length) void Promise.allSettled(landings.map((animation) => animation.finished)).then(this.place)
  }

  private place = (): void => {
    const lit = this.litElements
    if (this.element.hidden || !lit.length) return
    const origin = boxOf(this.board)
    const { width, height } = boxOf(this.element)
    const frame = { left: 8, top: 8, width: origin.width - 16, height: origin.height - 16 }
    const inSight = [...this.board.querySelectorAll(IN_SIGHT)].map((element) => boxWithin(origin, element))
    const targets = lit.map((element) => boxWithin(origin, element))
    const at = placeBubble({ width, height }, targets, frame, inSight)
    this.element.style.setProperty("--guide-x", `${Math.round(at.left)}px`)
    this.element.style.setProperty("--guide-y", `${Math.round(at.top)}px`)
  }

  private pointedAt(step: HTMLElement): HTMLElement[] {
    const { act, spot, side, slot } = step.dataset
    const selectors: Record<string, string> = {
      track: ".arena-track",
      slot: `.arena-slot[data-side="${side}"][data-slot="${slot}"]`,
      family: ".arena-side--mine .arena-chip--on",
      pile: ".arena-pile--mine",
      hand: ".arena-hand__fan .arena-hand__card",
      end: ".arena-console__end",
    }
    const places = this.board.querySelectorAll<HTMLElement>(selectors[spot ?? ""] ?? ".arena-mat")
    const card = act === "play" ? this.cardOf(step) : null
    return [...(card ? [card] : []), ...places]
  }

  private light(lit: HTMLElement[]): void {
    this.litElements.filter((element) => !lit.includes(element)).forEach((element) => delete element.dataset[LIT])
    lit.forEach((element) => (element.dataset[LIT] = ""))
  }

  private get litElements(): HTMLElement[] {
    return [...this.board.querySelectorAll<HTMLElement>("[data-guide-lit]")]
  }

  private nudge(): void {
    this.element.animate?.([{ scale: "1" }, { scale: "1.06" }, { scale: "1" }], 260)
  }

  private awaitsCard(step: HTMLElement): boolean {
    return step.dataset.act === "play" && !this.cardOf(step)?.closest(`.arena-slot[data-slot="${step.dataset.slot}"]`)
  }

  private cardOf(step: HTMLElement): HTMLElement | null {
    return this.board.querySelector(`.arena-hand__card[data-index="${step.dataset.card}"]`)
  }

  private get current(): HTMLElement | undefined {
    return this.stepTargets[this.index]
  }
}

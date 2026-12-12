import { litSegments } from "./duel_lanes"
import { placeSide } from "./duel_lanes_board"
import { particlesOn, type Particles } from "./duel_lanes_particles"
import { markWatched, planStage, unwatched, type StageSide, type StageTurn, type Step } from "./duel_lanes_stage"
import * as effect from "./duel_lanes_stage_effects"
import * as strike from "./duel_lanes_stage_strike"
import { motionReduced } from "./motion"
import { postForm } from "./request"
import { cloneContent } from "./templates"

export type Staging = { done: Promise<void>; abort: () => void }

const SIDES: StageSide[] = ["mine", "theirs"]

const POP_MS = 640
const POP: Keyframe[] = [
  { scale: ".4", translate: "0 0", opacity: 0, easing: "ease-out" },
  { scale: "1.6", translate: "0 0", opacity: 1, offset: 0.12, easing: "ease-in-out" },
  { scale: ".92", translate: "0 0", opacity: 1, offset: 0.24, easing: "ease-in-out" },
  { scale: "1", translate: "0 0", opacity: 1, offset: 0.4, easing: "ease-out" },
  { scale: "1", translate: "0 -16px", opacity: 1, offset: 0.75, easing: "ease-in" },
  { scale: "1", translate: "0 -26px", opacity: 0 },
]

function stageTurnOf(replay: DocumentFragment, drawn: number): StageTurn {
  const cards = (root: ParentNode, selector: string) => effect.all(root, selector).length
  return {
    drops: cards(replay, "[data-side=theirs][data-placed]"),
    lanes: effect.all(replay, ".lanes-lane").map((lane) => ({
      cards: cards(lane, ".lanes-card"),
      mine: Number(lane.dataset.mineDealt),
      theirs: Number(lane.dataset.theirsDealt),
    })),
    worn: cards(replay, ".lanes-card > template") > 0,
    out: cards(replay, "[data-out]") > 0,
    drawn,
  }
}

const drawnOf = (replay: HTMLTemplateElement): string[] => replay.dataset.drawn!.split(" ").filter(Boolean)

class Run {
  private timers: number[] = []
  private animations: Animation[] = []
  private undo: Array<() => void> = []
  private readonly effects: effect.Effects
  private readonly score = { mine: 0, theirs: 0 }
  private particles: Particles | null = null

  constructor(
    private readonly root: HTMLElement,
    private readonly replays: HTMLTemplateElement[],
    private readonly resolved: (replay: HTMLTemplateElement) => void,
  ) {
    this.effects = {
      reduced: motionReduced(),
      later: (delay, run) => void this.timers.push(window.setTimeout(run, delay)),
      animate: (element, frames, options) => {
        if (this.effects.reduced) return null
        const animation = element.animate(frames, options)
        this.animations.push(animation)
        return animation
      },
      burst: (at, burst) => {
        if (!this.effects.reduced) this.particles?.burst(at, burst)
      },
    }
  }

  start(finished: () => void): void {
    this.lock()
    this.keep()
    for (const replay of this.replays)
      for (const index of drawnOf(replay)) {
        const place = this.place(index)
        if (place) place.dataset.stageHeld = ""
      }
    this.play(0, finished)
  }

  restore(): void {
    this.timers.splice(0).forEach((timer) => window.clearTimeout(timer))
    this.animations.splice(0).forEach((animation) => animation.cancel())
    this.undo.splice(0).forEach((undo) => undo())
  }

  private one<T extends HTMLElement = HTMLElement>(selector: string): T | null {
    return this.root.querySelector<T>(selector)
  }

  private place(index: string): HTMLElement | null {
    return this.one(`.lanes-player__hand [data-focus-key="hand:${index}"]`)?.parentElement ?? null
  }

  private value(side: StageSide): HTMLElement {
    return this.one(`.lanes-score__side--${side} .lanes-score__value`)!
  }

  private lock(): void {
    this.root.dataset.staging = ""
    const buttons = effect.all(this.root, ".lanes-player__hand button, .lanes-player__reveal, .lanes-opponent__card")
    const locked = buttons.filter((button) => !button.hasAttribute("aria-disabled"))
    locked.forEach((button) => button.setAttribute("aria-disabled", "true"))
    this.undo.push(() => {
      delete this.root.dataset.staging
      locked.forEach((button) => button.removeAttribute("aria-disabled"))
      effect.all(this.root, "[data-stage-held]").forEach((place) => delete place.dataset.stageHeld)
    })
  }

  private keep(): void {
    const texts = [this.value("mine"), this.value("theirs"), this.one(".lanes-player__pile")!]
    const words = texts.map((element) => element.textContent)
    const segments = effect.all(this.root, ".lanes-score .lanes-score__segment")
    const lit = segments.map((segment) => segment.classList.contains("is-lit"))
    const first = Number(this.replays[0].dataset.turn)
    const pending = effect.all(this.root, ".lanes-journal__row").filter((row) => Number(row.dataset.turn) >= first)
    const hidden = [
      this.one(".lanes-board__table")!,
      this.one(".lanes-board__header .lanes-board__turn"),
      this.one(".lanes-board__header .lanes-clock"),
      this.opponentHand(),
      this.one(".lanes-player__draw"),
      ...pending,
    ]
    hidden.forEach((element) => element && (element.hidden = true))
    const regions = effect.all(this.root, "[data-duel-lanes-region]")
    const names = regions.map((region) => region.getAttribute("aria-label")!)
    this.undo.push(() => {
      regions.forEach((region, index) => region.setAttribute("aria-label", names[index]))
      texts.forEach((element, index) => (element.textContent = words[index]))
      segments.forEach((segment, index) => segment.classList.toggle("is-lit", lit[index]))
      hidden.forEach((element) => element && (element.hidden = false))
    })
  }

  private opponentHand(): HTMLElement {
    return this.one("[data-opponent-hand]")!
  }

  private stageOpponentHand(replay: DocumentFragment): HTMLElement {
    const hand = replay.querySelector<HTMLElement>("[data-opponent-hand]")!
    effect.all(hand, "button").forEach((button) => {
      button.setAttribute("aria-disabled", "true")
      button.tabIndex = -1
    })
    this.opponentHand().after(hand)
    return hand
  }

  // What the turn leaves behind shows once its cards are drawn: its journal line, and the hands and pile as they are now.
  private settleTurn(turn: string, next: HTMLTemplateElement | undefined, staged: HTMLElement): void {
    const row = this.one(`.lanes-journal__row[data-turn="${turn}"]`)
    if (row) row.hidden = false
    if (next) return void staged.replaceChildren(...cloneContent(next).querySelector("[data-opponent-hand]")!.children)
    staged.hidden = true
    this.opponentHand().hidden = false
    const draw = this.one(".lanes-player__draw")
    if (draw) draw.hidden = false
  }

  private mount(replay: HTMLTemplateElement) {
    const content = cloneContent(replay)
    const part = (selector: string) => content.querySelector<HTMLElement>(selector)!
    const table = part(".lanes-board__table--staged")
    const label = part(".lanes-board__turn")
    const layer = part(".lanes-stage__layer")
    const flash = part(".lanes-stage__flash")
    const sparks = {
      mine: effect.all(layer, ".lanes-stage__spark--mine"),
      theirs: effect.all(layer, ".lanes-stage__spark--theirs"),
    }
    const particles = particlesOn(layer.querySelector("canvas")!)
    this.particles = particles
    const hand = this.stageOpponentHand(content)
    const mounted = [hand, table, label, layer]
    this.one(".lanes-player__pile")!.textContent = part(".lanes-player__pile").textContent
    this.one(".lanes-board__table")!.after(table)
    this.one(".lanes-board__header")!.append(label)
    this.root.append(layer)
    for (const side of effect.all(table, ".lanes-lane__side")) placeSide(Array.from(side.children) as HTMLElement[])
    if (!this.effects.reduced)
      effect.all(table, "[data-side=theirs][data-placed]").forEach((card) => (card.dataset.pending = ""))
    for (const side of SIDES) {
      const region = this.one(`[data-duel-lanes-region="${side}"]`)!
      region.setAttribute("aria-label", replay.dataset[`${side}Region`]!)
    }
    this.score.mine = Number(replay.dataset.mineScore)
    this.score.theirs = Number(replay.dataset.theirsScore)
    this.paintScore()
    const unmount = () => {
      particles.clear()
      mounted.forEach((element) => element.remove())
      effect.all(this.root, ".lanes-score__side .lanes-score__pop").forEach((pop) => pop.remove())
    }
    this.undo.unshift(unmount)
    return { hand, table, layer, flash, sparks, unmount }
  }

  private play(position: number, finished: () => void): void {
    const replay = this.replays[position]
    const turn = stageTurnOf(replay.content, drawnOf(replay).length)
    const stage = this.mount(replay)
    const next = this.replays[position + 1]
    const field = this.one(".lanes-board__field")!
    const charge = strike.charger(this.effects, stage.layer)
    const lane = (number: number) => stage.table.querySelector<HTMLElement>(`[data-lane="${number}"]`)!
    const dropping = () => effect.all(stage.table, "[data-side=theirs][data-placed]")
    const run = (step: Step): void => {
      switch (step.kind) {
        case "settle":
          return effect.settle(this.effects, stage.table)
        case "drop":
          return effect.drop(this.effects, dropping()[step.card])
        case "land":
          return effect.land(this.effects, dropping()[step.card], field)
        case "figures":
          return this.figures(stage.table)
        case "frame":
          return strike.frame(this.effects, lane(step.lane))
        case "unframe":
          return strike.unframe(this.effects, lane(step.lane))
        case "windup":
          return charge.windup(lane(step.lane))
        case "dash":
          return charge.dash(lane(step.lane))
        case "back":
          return charge.back(lane(step.lane))
        case "hit":
          return strike.hit(this.effects, lane(step.lane), field, stage.flash, step)
        case "spark": {
          const end = this.one(`.lanes-score__half--${step.side}`)!
          const strip = lane(step.lane).querySelector("[data-stage-after]")!
          return strike.spark(this.effects, stage.sparks[step.side], strip, end)
        }
        case "score":
          return this.count(lane(step.lane), step.side, step.amount, step.pace)
        case "wear":
          return effect.wear(this.effects, stage.table)
        case "leave":
          return effect.leave(this.effects, stage.table)
        case "draw": {
          const pile = next?.content.querySelector(".lanes-player__pile")
          if (pile) this.one(".lanes-player__pile")!.textContent = pile.textContent
          for (const index of drawnOf(replay)) {
            const place = this.place(index)
            if (place) effect.draw(this.effects, place)
          }
          return this.settleTurn(replay.dataset.turn!, next, stage.hand)
        }
        case "end":
          this.settleTurn(replay.dataset.turn!, next, stage.hand)
          this.resolved(replay)
          if (!next) return finished()
          stage.unmount()
          return this.play(position + 1, finished)
      }
    }
    for (const step of planStage(turn, this.effects.reduced)) this.effects.later(step.at, () => run(step))
  }

  private figures(table: HTMLElement): void {
    for (const lane of effect.all(table, ".lanes-lane")) {
      lane.querySelector<HTMLElement>("[data-stage-before]")!.hidden = true
      lane.querySelector<HTMLElement>("[data-stage-after]")!.hidden = false
      lane.setAttribute("aria-label", lane.dataset.afterLabel!)
    }
  }

  private count(lane: HTMLElement, side: StageSide, amount: number, pace: number): void {
    const words = lane.querySelector<HTMLElement>(`.lanes-score__pop[data-side=${side}]`)!
    const holder = this.value(side).parentElement!
    holder.querySelector(".lanes-score__pop")?.remove()
    const pop = words.cloneNode(true) as HTMLElement
    pop.hidden = false
    holder.append(pop)
    this.effects.animate(pop, POP, { duration: POP_MS, fill: "forwards" })
    const add = (points: number) => {
      this.score[side] += points
      this.paintScore()
    }
    if (pace === 0) return add(amount)
    const end = this.one(`.lanes-score__half--${side}`)!
    strike.strikeBar(this.effects, this.one(".lanes-score__track")!, end, this.one(".lanes-board__field")!, side)
    for (let point = 1; point <= amount; point++) this.effects.later(point * pace, () => add(1))
  }

  private paintScore(): void {
    for (const side of SIDES) this.value(side).textContent = String(this.score[side])
    const lit = litSegments(this.score.mine - this.score.theirs)
    const halves = { mine: lit.lead, theirs: lit.trail }
    for (const side of SIDES) {
      effect
        .all(this.root, `.lanes-score .lanes-score__half--${side} .lanes-score__segment`)
        .forEach((segment, index) => {
          const on = index < halves[side]
          if (on && !segment.classList.contains("is-lit"))
            this.effects.animate(segment, [{ filter: "saturate(0) brightness(3)" }, { filter: "none" }], {
              duration: 120,
              easing: "ease-out",
            })
          segment.classList.toggle("is-lit", on)
        })
    }
  }
}

export function stageReplays(
  root: HTMLElement,
  replays: HTMLTemplateElement[],
  token: string,
  on: { resolved: (replay: HTMLTemplateElement) => void; played: () => void },
): Staging | null {
  const pending = replays.filter((replay) => unwatched(token, Number(replay.dataset.turn)))
  if (pending.length === 0 || document.documentElement.hasAttribute("data-turbo-preview")) return null
  const run = new Run(root, pending, on.resolved)
  let settle = () => {}
  const done = new Promise<void>((resolve) => (settle = resolve))
  const end = () => {
    run.restore()
    settle()
  }
  run.start(() => {
    const last = pending[pending.length - 1]
    markWatched(token, Number(last.dataset.turn))
    end()
    const seen = new URLSearchParams({ turn: last.dataset.turn! })
    postForm(last.dataset.seenUrl!, seen, { keepalive: true }).catch(() => {})
    on.played()
  })
  return { done, abort: end }
}

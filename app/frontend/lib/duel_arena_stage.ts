import { CardFigures } from "./duel_arena_figures"
import { beats, duration, foe, lastStrike, type Beat, type Power, type Side, type Spot } from "./duel_arena_replay"

export type BarState = { lead: number; goal: number }

type Fall = { spot: Spot; at: number; only: string; last: boolean }

const STRIKE_LANDS_MS = 500
const STRIKE_ENDS_MS = 1040
const LANDING_MS = 460
const LANDING_SLAMS_MS = 230
const POWER_ACTS_MS = 500
const POINTS_FLY_MS = 560
const POWER_ENDS_MS = 1150
const UNCAUSED = ":not([data-cause])"
const SCORED = ':is([data-kind="points"], [data-kind="bonus"])'
const FLASH_ENDS_MS = 700
const BAR_STEPS = 20

export function barState(root: HTMLElement): BarState | undefined {
  const bar = root.querySelector(".arena-bar")
  const goal = Number(bar?.getAttribute("aria-valuemax"))
  return bar && goal ? { lead: Number(bar.getAttribute("aria-valuenow")), goal } : undefined
}

export function fillStep(bar: BarState): number {
  return Math.min(Math.floor((Math.abs(bar.lead) * BAR_STEPS) / bar.goal), BAR_STEPS)
}

// Plays the last revealed turn on the freshly rendered board, one beat at a time; a tap on the board skips to the end.
export class TurnStage {
  private timers: number[] = []
  private readonly flashes = new Map<HTMLElement, Map<string, number>>()
  private readonly after: BarState | undefined
  private readonly figures: CardFigures
  private finished = false
  private shown: BarState | undefined
  private release: () => void = () => {}
  readonly done: Promise<void> = new Promise((resolve) => (this.release = resolve))

  constructor(
    private readonly root: HTMLElement,
    private readonly before: BarState | undefined,
  ) {
    this.after = barState(root)
    this.figures = new CardFigures(root)
  }

  play(elapsed = 0): number {
    this.root.classList.add("arena--replay")
    this.paintBar(this.before)
    this.root.addEventListener("pointerdown", () => this.finish(), { once: true })
    const queue = beats(this.spots('[data-arrived][data-side="theirs"]'), this.fighters(), this.powers())
    const falls = this.falls(queue)
    let at = 0
    queue.forEach((beat, index) => {
      const falling = falls.filter((fall) => fall.at === index)
      if (at < elapsed) this.skip(beat, falling)
      else this.later(at - elapsed, () => this.show(beat, falling))
      at += duration(beat)
    })
    this.later(Math.max(at - elapsed, 0), () => this.finish())
    return at
  }

  finish(): void {
    if (this.finished) return
    this.finished = true
    this.timers.forEach((timer) => window.clearTimeout(timer))
    this.paintBar(this.after)
    this.figures.endAll()
    this.root
      .querySelectorAll(".arena-slot[data-opening]")
      .forEach((slot) => slot.classList.add("arena-slot--unlocked"))
    this.root.classList.replace("arena--replay", "arena--replayed")
    this.release()
  }

  get playing(): boolean {
    return !this.finished
  }

  // A board rendered again mid-playback takes the beats already played as done, without playing them twice.
  private skip(beat: Beat, falling: Fall[]): void {
    const done = (slot: Element | null | undefined) => slot?.classList.add("arena-slot--landed", "arena-slot--still")
    if (beat.kind === "arrive") done(this.slot(beat.spot))
    if (beat.kind === "power") {
      this.caused(beat.cause, "summon").forEach(done)
      this.figures.shift(beat.cause)
      this.scorePower(beat)
    }
    if (beat.kind === "strike") {
      this.dealt(beat.strikers).forEach(({ slot, mark }) => this.figures.hit(slot, Number(mark.dataset.amount)))
      this.move(this.worth(this.scored(beat.strikers)))
    }
    falling.filter((fall) => fall.last).forEach((fall) => done(this.slot(fall.spot)))
  }

  private fall(falling: Fall[]): void {
    for (const { spot, only, last } of falling) {
      const slot = this.slot(spot)
      if (last) slot?.querySelector(".arena-slot__fallen")?.classList.add("arena-slot__fallen--gone")
      this.reveal(slot, "out", only)
      this.reveal(slot, "revive", only)
      if (slot && only === UNCAUSED) this.figures.end(slot)
    }
  }

  private show(beat: Beat, falling: Fall[]): void {
    if (beat.kind === "arrive") this.land(this.slot(beat.spot))
    if (beat.kind === "power") this.empower(beat, falling)
    if (beat.kind === "strike") {
      const strikers = beat.strikers.map((spot) => this.slot(spot))
      const clash = new Set(beat.strikers.map((spot) => spot.side)).size > 1
      for (const slot of strikers) slot?.classList.add("arena-slot--strike")
      if (clash) for (const slot of strikers) slot?.classList.add("arena-slot--clash")
      this.later(STRIKE_ENDS_MS, () => {
        strikers.forEach((slot) => slot?.classList.remove("arena-slot--strike", "arena-slot--clash"))
        this.fall(falling)
      })
      this.later(STRIKE_LANDS_MS, () => {
        this.sendPoints(this.scored(beat.strikers))
        this.jolt(beat.struck.some((spot) => !this.slot(spot)?.querySelector(":scope > .arena-slot__card")))
        for (const spot of beat.struck) {
          const slot = this.slot(spot)
          if (slot && !slot.querySelector(":scope > .arena-slot__card")) this.flash(slot, "arena-slot--blasted")
        }
        this.dealt(beat.strikers).forEach(({ slot, mark }) => this.hurt(slot, mark))
      })
    }
    if (beat.kind === "settle") {
      this.root
        .querySelectorAll<HTMLElement>(`.arena-slot > .arena-mark[data-kind="hit"]:not([data-by])${UNCAUSED}`)
        .forEach((mark) => this.hurt(mark.parentElement!, mark))
      this.fall(falling)
      this.figures.endAll()
      this.reveal(this.root, "fatigue")
      this.sendPoints([...this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-kind="bonus"]${UNCAUSED}`)])
      this.later(POINTS_FLY_MS, () => this.paintBar(this.after))
    }
  }

  // A power: its card flares under its name, then what it does lands (summons, hits, boosts, cards drawn, points).
  private empower(beat: Extract<Beat, { kind: "power" }>, falling: Fall[]): void {
    const source = this.slot(beat.spot)
    const own = this.powerMark(beat)
    source?.classList.add("arena-slot--powering")
    own?.classList.add("arena-mark--shown")
    this.later(POWER_ACTS_MS, () => {
      this.caused(beat.cause, "summon").forEach((slot) => this.land(slot))
      const hits = this.caused(beat.cause, "hit")
      hits.forEach((slot) => this.strike(slot))
      if (hits.length) this.jolt()
      this.caused(beat.cause, "boost").forEach((slot) => this.flash(slot, "arena-slot--boosted"))
      this.root
        .querySelectorAll(`.arena-mark[data-cause="${beat.cause}"]:not([data-kind="power"], [data-kind="upkeep"])`)
        .forEach((mark) => mark.classList.add("arena-mark--shown"))
      this.figures.shift(beat.cause)
      this.scorePower(beat)
    })
    this.later(POWER_ENDS_MS, () => {
      source?.classList.remove("arena-slot--powering")
      this.fall(falling)
    })
  }

  private powerMark(beat: Extract<Beat, { kind: "power" }>): HTMLElement | null | undefined {
    return this.slot(beat.spot)?.querySelector<HTMLElement>(
      `.arena-mark[data-cause="${beat.cause}"]:is([data-kind="power"], [data-kind="upkeep"])`,
    )
  }

  private scorePower(beat: Extract<Beat, { kind: "power" }>): void {
    const own = this.powerMark(beat)
    const bonuses = this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-cause="${beat.cause}"]${SCORED}`)
    this.move(this.worth([...(own ? [own] : []), ...bonuses]))
  }

  private hurt(slot: HTMLElement, mark: HTMLElement): void {
    this.strike(slot)
    mark.classList.add("arena-mark--shown")
    this.figures.hit(slot, Number(mark.dataset.amount))
  }

  // The hits a strike deals, the one it aimed and the ones it splashed.
  private dealt(strikers: Spot[]): { slot: HTMLElement; mark: HTMLElement }[] {
    return strikers.flatMap((striker) =>
      [
        ...this.root.querySelectorAll<HTMLElement>(
          `.arena-slot[data-side="${foe(striker.side)}"] > .arena-mark[data-kind="hit"][data-by="${striker.slot}"]`,
        ),
      ].map((mark) => ({ slot: mark.parentElement!, mark })),
    )
  }

  private strike(slot: HTMLElement): void {
    this.flash(slot, "arena-slot--struck")
  }

  private jolt(hard = false): void {
    const mat = this.root.querySelector<HTMLElement>(".arena-mat")
    if (!mat) return
    mat.classList.remove("arena-mat--jolted", "arena-mat--quaked")
    this.flash(mat, hard ? "arena-mat--quaked" : "arena-mat--jolted")
  }

  // A look left on would keep its animation over the next one: a boosted card would not lunge, a struck one not shatter.
  private flash(element: HTMLElement, look: string): void {
    const looks = this.flashes.get(element) ?? new Map<string, number>()
    this.flashes.set(element, looks)
    window.clearTimeout(looks.get(look))
    element.classList.remove(look)
    void element.offsetWidth
    element.classList.add(look)
    looks.set(
      look,
      this.later(FLASH_ENDS_MS, () => element.classList.remove(look)),
    )
  }

  private caused(cause: number, kind: string): HTMLElement[] {
    return [
      ...this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-cause="${cause}"][data-kind="${kind}"]`),
    ].flatMap((mark) => mark.closest<HTMLElement>(".arena-slot") ?? [])
  }

  private powers(): Power[] {
    return [
      ...this.root.querySelectorAll<HTMLElement>('.arena-mark:is([data-kind="power"], [data-kind="upkeep"])'),
    ].flatMap((mark) => {
      const slot = mark.closest<HTMLElement>(".arena-slot")
      if (!slot) return []
      const spot = { side: slot.dataset.side as Side, slot: Number(slot.dataset.slot) }
      return [{ cause: Number(mark.dataset.cause), spot, upkeep: mark.dataset.kind === "upkeep" }]
    })
  }

  // A card a power killed falls with that power; one a strike killed, once it has struck and taken its last blow; one
  // that tired or lost what held it up, as the turn settles.
  private falls(queue: Beat[]): Fall[] {
    return this.spots(':has(> .arena-mark[data-kind="out"])').flatMap((spot) => {
      const outs = this.outs(this.slot(spot)!)
      return outs.map((mark, index) => {
        const { cause, by } = mark.dataset
        return {
          spot,
          at: this.fallsAt(queue, spot, cause, by),
          only: cause === undefined ? UNCAUSED : `[data-cause="${cause}"]`,
          last: index === outs.length - 1,
        }
      })
    })
  }

  private fallsAt(queue: Beat[], spot: Spot, cause?: string, by?: string): number {
    if (cause !== undefined) return queue.findIndex((beat) => beat.kind === "power" && beat.cause === Number(cause))
    if (by === undefined) return queue.length - 1
    return lastStrike(queue, spot, { side: foe(spot.side), slot: Number(by) })
  }

  private land(slot: HTMLElement | null): void {
    slot?.classList.add("arena-slot--landed", "arena-slot--landing")
    this.later(LANDING_SLAMS_MS, () => this.jolt())
    this.later(LANDING_MS, () => slot?.classList.remove("arena-slot--landing"))
  }

  private reveal(scope: Element | null | undefined, kind: string, only = ""): void {
    scope
      ?.querySelectorAll(`.arena-mark[data-kind="${kind}"]${only}`)
      .forEach((mark) => mark.classList.add("arena-mark--shown"))
  }

  private paintBar(state: BarState | undefined): void {
    const bar = this.root.querySelector(".arena-bar")
    const fill = bar?.querySelector(".arena-bar__fill")
    const lead = bar?.querySelector(".arena-bar__lead")
    if (!state || !bar || !fill || !lead) return
    const side = state.lead < 0 ? "behind" : "ahead"
    bar.classList.toggle("arena-bar--ahead", state.lead > 0)
    bar.classList.toggle("arena-bar--behind", state.lead < 0)
    fill.className = `arena-bar__fill arena-bar__fill--${side} arena-bar__fill--w${fillStep(state)}`
    lead.textContent = state.lead ? String(Math.abs(state.lead)) : ""
    this.shown = state
  }

  // Points fly from the card that scored them into the bar, which moves as they land.
  private sendPoints(marks: HTMLElement[]): void {
    const bar = this.root.querySelector(".arena-bar")?.getBoundingClientRect()
    for (const mark of marks) {
      const from = mark.getBoundingClientRect()
      if (bar) {
        mark.style.setProperty("--fly-x", `${bar.left + bar.width / 2 - (from.left + from.width / 2)}px`)
        mark.style.setProperty("--fly-y", `${bar.top + bar.height / 2 - (from.top + from.height / 2)}px`)
      }
      mark.classList.add("arena-mark--shown", "arena-mark--flying")
    }
    this.later(POINTS_FLY_MS, () => this.move(this.worth(marks)))
  }

  private scored(strikers: Spot[]): HTMLElement[] {
    return strikers.flatMap((spot) => [
      ...(this.slot(spot)?.querySelectorAll<HTMLElement>(`.arena-mark[data-kind="points"]${UNCAUSED}`) ?? []),
    ])
  }

  private worth(marks: HTMLElement[]): number {
    return marks.reduce((sum, mark) => {
      const mine = mark.closest<HTMLElement>(".arena-slot")?.dataset.side === "mine"
      return sum + Number(mark.dataset.amount ?? 0) * (mine ? 1 : -1)
    }, 0)
  }

  private move(points: number): void {
    if (!points || !this.shown) return
    this.paintBar({ ...this.shown, lead: this.shown.lead + points })
    const bar = this.root.querySelector<HTMLElement>(".arena-bar")
    if (bar) this.flash(bar, "arena-bar--kicked")
  }

  private slot(spot: Spot): HTMLElement | null {
    return this.root.querySelector(`.arena-slot[data-side="${spot.side}"][data-slot="${spot.slot}"]`)
  }

  private spots(selector: string): Spot[] {
    return [...this.root.querySelectorAll<HTMLElement>(`.arena-slot${selector}`)].map((slot) => ({
      side: slot.dataset.side as Side,
      slot: Number(slot.dataset.slot),
    }))
  }

  // Every card in play strikes, except one a power killed before the strikes.
  private fighters(): Spot[] {
    return this.spots(":not(.arena-slot--committed):has(> .arena-slot__card)").filter((spot) => {
      const slot = this.slot(spot)!
      return !slot.querySelector(":scope > .arena-slot__fallen") || this.outs(slot).at(-1)?.dataset.cause === undefined
    })
  }

  private outs(slot: HTMLElement): HTMLElement[] {
    return [...slot.querySelectorAll<HTMLElement>('.arena-mark[data-kind="out"]')]
  }

  private later(ms: number, run: () => void): number {
    const timer = window.setTimeout(run, ms)
    this.timers.push(timer)
    return timer
  }
}

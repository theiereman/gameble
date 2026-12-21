import { beats, duration, lastStrike, type Beat, type Power, type Side, type Spot } from "./duel_arena_replay"

export type BarState = { lead: number; goal: number }

const STRIKE_LANDS_MS = 400
const STRIKE_ENDS_MS = 820
const LANDING_MS = 460
const LANDING_SLAMS_MS = 230
const POWER_ACTS_MS = 500
const POINTS_FLY_MS = 560
const POWER_ENDS_MS = 1150
const UNCAUSED = ":not([data-cause])"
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
  private readonly after: BarState | undefined
  private finished = false
  private shown: BarState | undefined
  private release: () => void = () => {}
  readonly done: Promise<void> = new Promise((resolve) => (this.release = resolve))

  constructor(
    private readonly root: HTMLElement,
    private readonly before: BarState | undefined,
  ) {
    this.after = barState(root)
  }

  play(elapsed = 0): number {
    this.root.classList.add("arena--replay")
    this.paintBar(this.before)
    this.root.addEventListener("pointerdown", () => this.finish(), { once: true })
    const queue = beats(this.spots('[data-arrived][data-side="theirs"]'), this.fighters(), this.powers())
    const falls = this.spots(":has(> .arena-slot__fallen)").map((spot) => ({ spot, at: this.fallsAt(queue, spot) }))
    let at = 0
    queue.forEach((beat, index) => {
      const falling = falls.filter((fall) => fall.at === index).map((fall) => this.slot(fall.spot))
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
  private skip(beat: Beat, falling: (HTMLElement | null)[]): void {
    const done = (slot: Element | null | undefined) => slot?.classList.add("arena-slot--landed", "arena-slot--still")
    if (beat.kind === "arrive") done(this.slot(beat.spot))
    if (beat.kind === "power") this.caused(beat.cause, "summon").forEach(done)
    if (beat.kind === "power" || beat.kind === "strike") falling.forEach(done)
    if (beat.kind === "settle") this.root.querySelectorAll(".arena-slot:has(> .arena-slot__fallen)").forEach(done)
  }

  private fall(slots: (Element | null)[]): void {
    for (const slot of slots) {
      slot?.querySelector(".arena-slot__fallen")?.classList.add("arena-slot__fallen--gone")
      this.reveal(slot, "out")
      this.reveal(slot, "revive")
    }
  }

  private show(beat: Beat, falling: (HTMLElement | null)[]): void {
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
        this.sendPoints(beat.strikers)
        this.jolt(beat.struck.some((spot) => !this.slot(spot)?.querySelector(":scope > .arena-slot__card")))
        for (const spot of beat.struck) {
          const slot = this.slot(spot)
          if (slot?.querySelector(`[data-kind="hit"]${UNCAUSED}`)) this.strike(slot)
          if (slot && !slot.querySelector(":scope > .arena-slot__card")) slot.classList.add("arena-slot--blasted")
          this.reveal(slot, "hit", UNCAUSED)
        }
      })
    }
    if (beat.kind === "settle") {
      this.fall([...this.root.querySelectorAll(".arena-slot:has(> .arena-slot__fallen)")])
      this.reveal(this.root, "fatigue")
      this.paintBar(this.after)
    }
  }

  // A power: its card flares under its name, then what it does lands (summons, hits, boosts, cards drawn, points).
  private empower(beat: Extract<Beat, { kind: "power" }>, falling: (HTMLElement | null)[]): void {
    const source = this.slot(beat.spot)
    const own = source?.querySelector<HTMLElement>(
      `.arena-mark[data-cause="${beat.cause}"]:is([data-kind="power"], [data-kind="upkeep"])`,
    )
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
      if (own) this.move(Number(own.dataset.amount ?? 0) * (beat.spot.side === "mine" ? 1 : -1))
    })
    this.later(POWER_ENDS_MS, () => {
      source?.classList.remove("arena-slot--powering")
      this.fall(falling)
    })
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

  private flash(slot: HTMLElement, look: string): void {
    slot.classList.remove(look)
    void slot.offsetWidth
    slot.classList.add(look)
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

  // A card a power killed falls with that power; one a strike killed, after the last strike it takes part in.
  private fallsAt(queue: Beat[], spot: Spot): number {
    const cause = this.slot(spot)?.querySelector<HTMLElement>('.arena-mark[data-kind="out"][data-cause]')?.dataset.cause
    if (cause === undefined) return lastStrike(queue, spot)
    return queue.findIndex((beat) => beat.kind === "power" && beat.cause === Number(cause))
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

  // A strike's points move the bar as they land; whatever else the turn scored lands with the settle.
  // A strike that hits an empty slot sends its points flying into the bar, which moves as they land.
  private sendPoints(strikers: Spot[]): void {
    const bar = this.root.querySelector(".arena-bar")?.getBoundingClientRect()
    for (const spot of strikers) {
      const mark = this.slot(spot)?.querySelector<HTMLElement>(`.arena-mark[data-kind="points"]${UNCAUSED}`)
      if (!mark) continue
      const from = mark.getBoundingClientRect()
      if (bar) {
        mark.style.setProperty("--fly-x", `${bar.left + bar.width / 2 - (from.left + from.width / 2)}px`)
        mark.style.setProperty("--fly-y", `${bar.top + bar.height / 2 - (from.top + from.height / 2)}px`)
      }
      mark.classList.add("arena-mark--shown", "arena-mark--flying")
    }
    this.later(POINTS_FLY_MS, () => this.score(strikers))
  }

  private score(strikers: Spot[]): void {
    if (!this.shown) return
    const points = strikers.reduce((sum, spot) => {
      const mark = this.slot(spot)?.querySelector<HTMLElement>(`.arena-mark[data-kind="points"]${UNCAUSED}`)
      return sum + Number(mark?.dataset.amount ?? 0) * (spot.side === "mine" ? 1 : -1)
    }, 0)
    this.move(points)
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

  private fighters(): Spot[] {
    return this.spots(':not(.arena-slot--committed):not(:has(.arena-mark[data-kind="out"][data-cause]))').filter(
      (spot) => [...(this.slot(spot)?.children ?? [])].some((child) => child.classList.contains("arena-slot__card")),
    )
  }

  private later(ms: number, run: () => void): void {
    this.timers.push(window.setTimeout(run, ms))
  }
}

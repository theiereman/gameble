import { CardFigures } from "./duel_arena_figures"
import { BLOW_MS, BoardEffects, FOE_FLIES_MS, SLAM_MS, WIND_UP_MS, type Blow } from "./duel_arena_effects"
import { BoardMarks, GONE, UNCAUSED, type Fall } from "./duel_arena_marks"
import { POINT_FLIES_MS, pointGap } from "./duel_arena_lead_effects"
import { OPENING_MS, openResult } from "./duel_arena_ending"
import { DEFEAT_MS, SHATTERED } from "./duel_arena_defeat"
import { beats, type Beat, type Side } from "./duel_arena_replay"
import { leadState, drawLead, type LeadState } from "./duel_arena_track"

const BEAT_MS = { arrive: 460, power: 1500, plan: 700, settle: 720, end: 1500 } as const
const STRIKE_LANDS_MS = WIND_UP_MS + BLOW_MS
const KILL_HOLDS_MS = 80
const HIT_HOLDS_MS = 50
const MISS_HOLDS_MS = 35
const FALL_STARTS_MS = 235
const RETURN_MS = 290
const FALL_GOES_ON_MS = 260
const SPOILS_LEAVE_MS = 90
const POINTS_LEAVE_MS = 110
const LANDS_MS = FOE_FLIES_MS + SLAM_MS
const POWER_ACTS_MS = 500
const POWER_ENDS_MS = 1150
const TIGHTENS_MS = 200
const SETTLED_MS = 640
const LOCKED_MS = 340
const NEXT_LOSER_MS = 75
const OWN_NAME = new Set(["power", "upkeep"])
const BOOST_ENDS_MS = 700

// Plays the last revealed turn on the freshly rendered board, one beat at a time; a tap on the board skips to the end.
export class TurnStage {
  private timers: number[] = []
  private readonly after: LeadState | undefined
  private readonly figures: CardFigures
  private readonly marks: BoardMarks
  private finished = false
  private striking: HTMLElement[] = []
  private openedAt = -OPENING_MS
  private shown: LeadState | undefined
  private release: () => void = () => {}
  readonly done: Promise<void> = new Promise((resolve) => (this.release = resolve))

  constructor(
    private readonly root: HTMLElement,
    private readonly before: LeadState | undefined,
    private readonly effects = new BoardEffects(root),
  ) {
    this.after = leadState(root)
    this.figures = new CardFigures(root)
    this.marks = new BoardMarks(root)
  }

  play(elapsed = 0): number {
    this.root.classList.add("arena--replay")
    this.paintLead(this.before)
    this.root.addEventListener("pointerdown", () => this.finish(), { once: true })
    const queue = beats(
      this.marks.spots('[data-arrived][data-side="theirs"]'),
      this.marks.fighters(),
      this.marks.powers(),
      this.marks.plans().length > 0,
    )
    if (this.outcome) queue.push({ kind: "end" })
    const falls = this.marks.falls(queue)
    let at = 0
    queue.forEach((beat, index) => {
      const falling = falls.filter((fall) => fall.at === index)
      if (at < elapsed) this.skip(beat, falling)
      else this.later(at - elapsed, () => this.show(beat, falling))
      at += this.duration(beat, falling)
    })
    this.later(Math.max(at - elapsed, 0), () => this.finish())
    return at
  }

  finish(): void {
    if (this.finished) return
    this.finished = true
    this.timers.forEach((timer) => window.clearTimeout(timer))
    this.effects.clear()
    this.paintLead(this.after)
    this.figures.endAll()
    this.root
      .querySelectorAll(".arena-slot[data-opening]")
      .forEach((slot) => slot.classList.add("arena-slot--unlocked"))
    this.root.classList.replace("arena--replay", "arena--replayed")
    if (this.outcome === "loss") this.root.classList.add(SHATTERED)
    this.openResult()
    this.release()
  }

  // The rating is often known just after the duel ends: the board that brings it wipes a result still opening, which starts over.
  reopenResult(): void {
    if (performance.now() - this.openedAt >= OPENING_MS) return
    this.effects.clear()
    this.openResult()
  }

  private openResult(): void {
    const result = this.root.querySelector<HTMLElement>(".arena-result")
    if (!result) return
    this.openedAt = performance.now()
    openResult(result, this.effects)
  }

  get playing(): boolean {
    return !this.finished
  }

  // A board rendered again mid-playback takes the beats already played as done, without playing them twice.
  private skip(beat: Beat, falling: Fall[]): void {
    const done = (slot: Element | null | undefined) => slot?.classList.add("arena-slot--landed", "arena-slot--still")
    if (beat.kind === "arrive") done(this.marks.slot(beat.spot))
    if (beat.kind === "power") {
      this.marks.caused(beat.cause, "summon").forEach(done)
      this.figures.shift(beat.cause)
      this.move(this.marks.worth(this.marks.powerPoints(beat)))
    }
    if (beat.kind === "plan") this.move(this.marks.worth(this.marks.plans()))
    if (beat.kind === "strike") {
      this.marks.hits(beat).forEach(({ slot, amount }) => this.figures.hit(slot, amount))
      const scored = this.marks.blows(beat).map(({ from }) => {
        const points = this.marks.pointsOf(beat, from)
        return from.dataset.side === "mine" ? points : -points
      })
      this.move(scored.reduce((sum, points) => sum + points, this.marks.worth(this.marks.spoils(beat))))
    }
    falling.forEach((fall) => this.leave(fall))
    falling.filter((fall) => fall.last).forEach((fall) => done(this.marks.slot(fall.spot)))
  }

  private duration(beat: Beat, falling: Fall[]): number {
    if (beat.kind === "end" && this.outcome === "loss") return LOCKED_MS + DEFEAT_MS
    if (beat.kind !== "strike") return BEAT_MS[beat.kind]
    const held = STRIKE_LANDS_MS + this.held(beat, falling)
    return held + (falling.length ? FALL_STARTS_MS + FALL_GOES_ON_MS : RETURN_MS)
  }

  private held(beat: Extract<Beat, { kind: "strike" }>, falling: Fall[]): number {
    if (falling.length) return KILL_HOLDS_MS
    return this.marks.hits(beat).length ? HIT_HOLDS_MS : MISS_HOLDS_MS
  }

  private fall(falling: Fall[]): void {
    for (const fall of falling) {
      const slot = this.marks.slot(fall.spot)
      if (fall.last && slot) this.effects.crumble(slot)
      this.leave(fall)
      this.reveal(slot, "revive", fall.only)
    }
  }

  // A card that falls for good leaves its slot; one a strike killed and that comes back stands there with its full life.
  private leave({ spot, only, last }: Fall): void {
    const slot = this.marks.slot(spot)
    const ghost = last && slot?.querySelector(".arena-slot__fallen")
    if (ghost) ghost.classList.add(GONE)
    else if (slot && only === UNCAUSED) this.figures.heal(slot)
  }

  private show(beat: Beat, falling: Fall[]): void {
    if (beat.kind === "arrive") this.arrive(this.marks.slot(beat.spot))
    if (beat.kind === "power") this.empower(beat, falling)
    if (beat.kind === "plan") this.sendPoints(this.marks.plans())
    if (beat.kind === "strike") this.strike(beat, falling)
    if (beat.kind === "settle") this.settle(falling)
    if (beat.kind === "end") this.end()
  }

  private strike(beat: Extract<Beat, { kind: "strike" }>, falling: Fall[]): void {
    const blows = this.marks.blows(beat)
    const held = this.held(beat, falling)
    const strikers = blows.map(({ from }) => from)
    this.raise(strikers)
    blows.forEach((blow) => this.effects.strike(blow))
    this.marks.answerMark(beat)?.classList.add("arena-mark--shown")
    this.later(this.duration(beat, falling), () => this.striking === strikers && this.raise([]))
    this.later(STRIKE_LANDS_MS, () => {
      this.effects.shake(falling.length ? 7 : held === HIT_HOLDS_MS ? 4 : 3, held, falling.length ? 300 : 240)
      blows.forEach((blow) => (blow.standing ? this.effects.recoil(blow) : this.missed(beat, blow)))
      this.marks.hits(beat).forEach(({ slot, amount }) => this.hurt(slot, amount, falling))
    })
    this.later(STRIKE_LANDS_MS + held + FALL_STARTS_MS, () => {
      if (falling.length) this.effects.shake(5, 0, 260)
      this.fall(falling)
      const spoils = this.marks.spoils(beat)
      if (spoils.length) this.later(SPOILS_LEAVE_MS, () => this.sendPoints(spoils))
    })
  }

  private raise(strikers: HTMLElement[]): void {
    this.striking.forEach((slot) => slot.classList.remove("arena-slot--strike"))
    strikers.forEach((slot) => slot.classList.add("arena-slot--strike"))
    this.striking = strikers
  }

  private missed(beat: Extract<Beat, { kind: "strike" }>, blow: Blow): void {
    this.effects.through(blow.to)
    const points = this.marks.pointsOf(beat, blow.from)
    if (!points) return
    this.effects.gained(blow.to, blow.from.dataset.side as Side, `+${points}`)
    this.later(POINTS_LEAVE_MS, () => this.fly(blow.to, blow.from.dataset.side as Side, points))
  }

  private settle(falling: Fall[]): void {
    this.root
      .querySelectorAll<HTMLElement>(`.arena-slot > .arena-mark[data-kind="hit"]:not([data-by])${UNCAUSED}`)
      .forEach((mark) => this.hurt(mark.parentElement!, Number(mark.dataset.amount), falling))
    this.fall(falling)
    this.figures.endAll()
    this.sendPoints(this.marks.settled())
    this.later(TIGHTENS_MS, () => this.tighten())
    this.later(SETTLED_MS, () => this.paintLead(this.after))
  }

  private tighten(): void {
    if (!this.after || !this.shown || this.after.goal >= this.shown.goal) return
    this.effects.lead.tighten()
    this.paintLead({ ...this.shown, goal: this.after.goal })
  }

  // The bar locks, then a beaten opponent's cards crumble one after the other; a player's own defeat blows the whole board up.
  private end(): void {
    if (this.outcome !== "win" && this.outcome !== "loss") return
    const winner = this.outcome === "win" ? "mine" : "theirs"
    if (this.after && Math.abs(this.after.lead) >= this.after.goal) this.effects.lead.lockBar(winner)
    if (winner === "theirs")
      return void this.later(LOCKED_MS, () => this.effects.shatter(this.root.querySelector(".arena-result__verdict")))
    const losers = this.marks
      .spots(`[data-side="theirs"]:has(> .arena-slot__card)`)
      .map((spot) => this.marks.slot(spot))
      .filter((slot) => this.marks.stands(slot)) as HTMLElement[]
    losers.reverse().forEach((slot, index) =>
      this.later(LOCKED_MS + index * NEXT_LOSER_MS, () => {
        this.effects.crumble(slot)
        slot.querySelector(":scope > .arena-slot__card")?.classList.add(GONE)
      }),
    )
  }

  private get outcome(): string | undefined {
    return this.root.querySelector<HTMLElement>(".arena-result")?.dataset.outcome
  }

  // A power: its card flares under its name, then what it does lands (summons, hits, boosts, cards drawn, points).
  private empower(beat: Extract<Beat, { kind: "power" }>, falling: Fall[]): void {
    const source = this.marks.slot(beat.spot)
    source?.classList.add("arena-slot--powering")
    this.marks.powerMark(beat)?.classList.add("arena-mark--shown")
    this.later(POWER_ACTS_MS, () => {
      this.marks.caused(beat.cause, "summon").forEach((slot) => this.land(slot))
      const hits = this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-cause="${beat.cause}"][data-kind="hit"]`)
      hits.forEach((mark) => this.hurt(mark.parentElement!, Number(mark.dataset.amount), falling, false))
      if (hits.length) this.effects.shake(4, HIT_HOLDS_MS, 240)
      this.marks.caused(beat.cause, "boost").forEach((slot) => this.boost(slot))
      this.root
        .querySelectorAll(`.arena-mark[data-cause="${beat.cause}"]:not([data-kind="power"], [data-kind="upkeep"])`)
        .forEach((mark) => mark.classList.add("arena-mark--shown"))
      this.figures.shift(beat.cause)
      this.sendPoints(this.marks.powerPoints(beat))
      this.later(FALL_STARTS_MS, () => this.fall(falling))
    })
    this.later(POWER_ENDS_MS, () => source?.classList.remove("arena-slot--powering"))
  }

  private hurt(slot: HTMLElement, amount: number, falling: Fall[], counted = true): void {
    if (counted) this.figures.hit(slot, amount)
    const killed = falling.some((fall) => fall.last && this.marks.slot(fall.spot) === slot)
    this.effects.hurt(slot, amount, killed)
  }

  // A look left on would keep its animation over the next one: a boosted card would not be boosted again.
  private boost(slot: HTMLElement): void {
    slot.classList.remove("arena-slot--boosted")
    void slot.offsetWidth
    slot.classList.add("arena-slot--boosted")
    this.later(BOOST_ENDS_MS, () => slot.classList.remove("arena-slot--boosted"))
  }

  private arrive(slot: HTMLElement | null): void {
    if (!slot) return
    this.effects.fly(slot)
    this.later(LANDS_MS, () => this.land(slot))
  }

  private land(slot: HTMLElement): void {
    slot.classList.add("arena-slot--landed")
    this.effects.slam(slot)
  }

  private reveal(scope: Element | null | undefined, kind: string, only = ""): void {
    scope
      ?.querySelectorAll(`.arena-mark[data-kind="${kind}"]${only}`)
      .forEach((mark) => mark.classList.add("arena-mark--shown"))
  }

  private paintLead(state: LeadState | undefined): void {
    if (!state) return
    drawLead(this.root, state)
    this.shown = state
  }

  // Points leave the card they come from, one grain each, and push the bar a notch as they reach it.
  private sendPoints(marks: HTMLElement[]): void {
    for (const mark of marks) {
      const amount = Number(mark.dataset.amount ?? 0)
      const from = mark.closest<HTMLElement>(".arena-slot, [data-side]")
      if (!amount || !from) continue
      const side = this.marks.sign(mark) > 0 ? "mine" : "theirs"
      const overflowing = mark.dataset.kind === "overflow"
      if (!OWN_NAME.has(mark.dataset.kind!)) this.effects.gained(from, side, `+${amount}`, overflowing ? 14 : 0)
      this.fly(from, side, amount)
    }
  }

  private fly(from: HTMLElement, side: Side, amount: number): void {
    this.effects.lead.points(from, side, amount)
    for (let point = 0; point < amount; point++)
      this.later(point * pointGap(amount) + POINT_FLIES_MS, () => {
        this.move(side === "mine" ? 1 : -1)
        this.effects.lead.notch(side)
      })
  }

  private move(points: number): void {
    if (!points || !this.shown) return
    this.paintLead({ ...this.shown, lead: this.shown.lead + points })
  }

  private later(ms: number, run: () => void): number {
    const timer = window.setTimeout(run, ms)
    this.timers.push(timer)
    return timer
  }
}

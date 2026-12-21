import { beats, duration, type Beat, type Side, type Spot } from "./duel_arena_replay"

export type BarState = { fill: string; lead: string }

const STRIKE_LANDS_MS = 400
const STRIKE_ENDS_MS = 820
const LANDING_MS = 460

export function barState(root: HTMLElement): BarState | undefined {
  const fill = root.querySelector(".arena-bar__fill")
  const lead = root.querySelector(".arena-bar__lead")
  return fill && lead ? { fill: fill.className, lead: lead.textContent ?? "" } : undefined
}

// Plays the last revealed turn on the freshly rendered board, one beat at a time; a tap on the board skips to the end.
export class TurnStage {
  private timers: number[] = []
  private readonly after: BarState | undefined
  private finished = false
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
    const queue = beats(this.spots('[data-arrived][data-side="theirs"]'), this.fighters())
    let at = 0
    for (const beat of queue) {
      if (at < elapsed) this.skip(beat)
      else this.later(at - elapsed, () => this.show(beat))
      at += duration(beat)
    }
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
  private skip(beat: Beat): void {
    const done = (slot: Element | null | undefined) => slot?.classList.add("arena-slot--landed", "arena-slot--still")
    if (beat.kind === "arrive") done(this.slot(beat.spot))
    if (beat.kind === "summon") this.summoned().forEach(done)
    if (beat.kind === "settle") this.root.querySelectorAll(".arena-slot:has(> .arena-slot__fallen)").forEach(done)
  }

  private show(beat: Beat): void {
    if (beat.kind === "arrive") this.land(this.slot(beat.spot))
    if (beat.kind === "summon") {
      for (const slot of this.summoned()) this.land(slot)
      this.reveal(this.root, "summon")
    }
    if (beat.kind === "strike") {
      const strikers = beat.strikers.map((spot) => this.slot(spot))
      const clash = new Set(beat.strikers.map((spot) => spot.side)).size > 1
      for (const slot of strikers) slot?.classList.add("arena-slot--strike")
      if (clash) for (const slot of strikers) slot?.classList.add("arena-slot--clash")
      this.later(STRIKE_ENDS_MS, () =>
        strikers.forEach((slot) => slot?.classList.remove("arena-slot--strike", "arena-slot--clash")),
      )
      this.later(STRIKE_LANDS_MS, () => {
        for (const spot of beat.strikers) this.reveal(this.slot(spot), "points")
        for (const spot of beat.struck) {
          const slot = this.slot(spot)
          if (slot?.querySelector('[data-kind="hit"]')) slot.classList.add("arena-slot--struck")
          this.reveal(slot, "hit")
        }
      })
    }
    if (beat.kind === "settle") {
      for (const ghost of this.root.querySelectorAll(".arena-slot__fallen"))
        ghost.classList.add("arena-slot__fallen--gone")
      for (const kind of ["out", "revive", "fatigue"]) this.reveal(this.root, kind)
      this.paintBar(this.after)
    }
  }

  private land(slot: HTMLElement | null): void {
    slot?.classList.add("arena-slot--landed", "arena-slot--landing")
    this.later(LANDING_MS, () => slot?.classList.remove("arena-slot--landing"))
  }

  private reveal(scope: Element | null | undefined, kind: string): void {
    scope
      ?.querySelectorAll(`.arena-mark[data-kind="${kind}"]`)
      .forEach((mark) => mark.classList.add("arena-mark--shown"))
  }

  private paintBar(state: BarState | undefined): void {
    const fill = this.root.querySelector(".arena-bar__fill")
    const lead = this.root.querySelector(".arena-bar__lead")
    if (!state || !fill || !lead) return
    fill.className = state.fill
    lead.textContent = state.lead
  }

  private slot(spot: Spot): HTMLElement | null {
    return this.root.querySelector(`.arena-slot[data-side="${spot.side}"][data-slot="${spot.slot}"]`)
  }

  private summoned(): HTMLElement[] {
    return [...this.root.querySelectorAll<HTMLElement>(".arena-slot")].filter((slot) =>
      slot.querySelector('.arena-mark[data-kind="summon"]'),
    )
  }

  private spots(selector: string): Spot[] {
    return [...this.root.querySelectorAll<HTMLElement>(`.arena-slot${selector}`)].map((slot) => ({
      side: slot.dataset.side as Side,
      slot: Number(slot.dataset.slot),
    }))
  }

  private fighters(): Spot[] {
    return this.spots(":not(.arena-slot--committed)").filter((spot) =>
      [...(this.slot(spot)?.children ?? [])].some((child) => child.classList.contains("arena-slot__card")),
    )
  }

  private later(ms: number, run: () => void): void {
    this.timers.push(window.setTimeout(run, ms))
  }
}

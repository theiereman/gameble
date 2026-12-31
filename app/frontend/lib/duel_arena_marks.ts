import { edge, foe, strikeOf, type Beat, type Power, type Side, type Spot } from "./duel_arena_replay"
import type { Blow } from "./duel_arena_effects"

export type Fall = { spot: Spot; at: number; only: string; last: boolean }

export const UNCAUSED = ":not([data-cause])"
export const GONE = "arena-slot__card--gone"
const SCORED = ':is([data-kind="points"], [data-kind="bonus"], [data-kind="fatigue"])'
const ALL_COLUMNS = 5
const TAKEN_FROM_BEARER = ["overflow", "fatigue"]

// Reads what a turn did from the marks the server left on the board's slots.
export class BoardMarks {
  constructor(private readonly root: HTMLElement) {}

  slot(spot: Spot): HTMLElement | null {
    return this.root.querySelector(`.arena-slot[data-side="${spot.side}"][data-slot="${spot.slot}"]`)
  }

  spots(selector: string): Spot[] {
    return [...this.root.querySelectorAll<HTMLElement>(`.arena-slot${selector}`)].map((slot) => ({
      side: slot.dataset.side as Side,
      slot: Number(slot.dataset.slot),
    }))
  }

  // Every card in play strikes, except one that fell before its column's turn or whose column the end of the duel cut off.
  fighters(): Spot[] {
    const struck = Number(this.root.dataset.struck ?? ALL_COLUMNS)
    return this.spots(":not(.arena-slot--committed):has(> .arena-slot__card)").filter((spot) => {
      const slot = this.slot(spot)!
      if (spot.slot >= struck) return false
      return !slot.querySelector(":scope > .arena-slot__fallen") || !this.fellBeforeStriking(spot.slot, this.outs(slot))
    })
  }

  private fellBeforeStriking(column: number, outs: HTMLElement[]): boolean {
    const { cause, by } = outs.at(-1)?.dataset ?? {}
    if (by !== undefined) return !edge(column) && Number(by) < column
    return cause !== undefined && !this.root.querySelector(`.arena-mark[data-kind="upkeep"][data-cause="${cause}"]`)
  }

  private outs(slot: HTMLElement): HTMLElement[] {
    return [...slot.querySelectorAll<HTMLElement>('.arena-mark[data-kind="out"]')]
  }

  powers(): Power[] {
    return [
      ...this.root.querySelectorAll<HTMLElement>('.arena-mark:is([data-kind="power"], [data-kind="upkeep"])'),
    ].flatMap((mark) => {
      const slot = mark.closest<HTMLElement>(".arena-slot")
      if (!slot) return []
      const spot = { side: slot.dataset.side as Side, slot: Number(slot.dataset.slot) }
      return [{ cause: Number(mark.dataset.cause), spot, upkeep: mark.dataset.kind === "upkeep" }]
    })
  }

  powerMark(beat: Extract<Beat, { kind: "power" }>): HTMLElement | null | undefined {
    return this.slot(beat.spot)?.querySelector<HTMLElement>(
      `.arena-mark[data-cause="${beat.cause}"]:is([data-kind="power"], [data-kind="upkeep"])`,
    )
  }

  powerPoints(beat: Extract<Beat, { kind: "power" }>): HTMLElement[] {
    const own = this.powerMark(beat)
    const bonuses = this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-cause="${beat.cause}"]${SCORED}`)
    return [...(own ? [own] : []), ...bonuses]
  }

  blows(beat: Extract<Beat, { kind: "strike" }>): Blow[] {
    const clash = beat.strikers.length > 1
    return beat.strikers.flatMap((spot, index) => {
      const from = this.slot(spot)
      const to = this.slot(beat.struck[index])
      return from && to ? [{ from, to, standing: this.stands(to), clash }] : []
    })
  }

  stands(slot: HTMLElement | null): boolean {
    return !!slot?.querySelector(`:scope > .arena-slot__card:not(.${GONE})`)
  }

  // The hits a strike deals, the one it aimed and the ones it splashed, and the one an edge card takes back.
  dealt(strikers: Spot[], kind = "hit"): { slot: HTMLElement; mark: HTMLElement }[] {
    return strikers.flatMap(({ side, slot }) => {
      const given = `.arena-slot[data-side="${foe(side)}"]:not(.arena-slot--edge) > [data-kind="${kind}"][data-by="${slot}"]`
      const taken = `.arena-slot--edge[data-side="${side}"][data-slot="${slot}"] > [data-kind="${kind}"][data-by]`
      return [...this.root.querySelectorAll<HTMLElement>(`${given}, ${taken}`)].map((mark) => ({
        slot: mark.parentElement!,
        mark,
      }))
    })
  }

  // What a strike scores once its victims fall: what went past their life, and what a survivor earns by falling.
  spoils(beat: Beat): HTMLElement[] {
    if (beat.kind !== "strike") return []
    return ["overflow", "bonus"].flatMap((kind) => this.dealt(beat.strikers, kind).map(({ mark }) => mark))
  }

  plans(): HTMLElement[] {
    return [...this.root.querySelectorAll<HTMLElement>('.arena-mark[data-kind="plan"]')]
  }

  settled(): HTMLElement[] {
    const kinds = ':is([data-kind="bonus"], [data-kind="fatigue"])'
    return [...this.root.querySelectorAll<HTMLElement>(`.arena-mark${kinds}${UNCAUSED}:not([data-by])`)]
  }

  caused(cause: number, kind: string): HTMLElement[] {
    return [
      ...this.root.querySelectorAll<HTMLElement>(`.arena-mark[data-cause="${cause}"][data-kind="${kind}"]`),
    ].flatMap((mark) => mark.closest<HTMLElement>(".arena-slot") ?? [])
  }

  scored(slot: HTMLElement): HTMLElement[] {
    return [...slot.querySelectorAll<HTMLElement>(`.arena-mark[data-kind="points"]${UNCAUSED}`)]
  }

  sum(marks: HTMLElement[]): number {
    return marks.reduce((sum, mark) => sum + Number(mark.dataset.amount ?? 0), 0)
  }

  worth(marks: HTMLElement[]): number {
    return marks.reduce((sum, mark) => sum + Number(mark.dataset.amount ?? 0) * this.sign(mark), 0)
  }

  // Points count for the side that carries them, except those that went past its card or that fatigue costs it.
  sign(mark: HTMLElement): number {
    const mine = mark.closest<HTMLElement>("[data-side]")?.dataset.side === "mine"
    return mine === TAKEN_FROM_BEARER.includes(mark.dataset.kind!) ? -1 : 1
  }

  // A card falls with the power or the strike that killed it; one that lost what held it up, as the turn settles.
  falls(queue: Beat[]): Fall[] {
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
    return strikeOf(queue, edge(spot.slot) ? spot : { side: foe(spot.side), slot: Number(by) })
  }
}

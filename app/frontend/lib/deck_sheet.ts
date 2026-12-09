import { type Places } from "./deck_editor"
import { statsOf, type Spread, type Stats } from "./deck_stats"
import { writeAttribute, writeHidden, writeText } from "./dom_writes"
import { motionReduced } from "./motion"
import { turnFit } from "./turn_fit"
import { t, type Template } from "./i18n"

type Strings = Record<string, Template>

export type Sheet = { budget: number; turnBudget: number; required: number; places: number }

const COUNT_MS = 500

const easeOut = (progress: number): number => 1 - (1 - progress) ** 3

// What the first turn's budget lets the deck do, as the one line under the deck.
export function turnLine(costs: readonly number[], budget: number, strings: Strings): string {
  if (costs.length < 2) return ""
  const fit = turnFit(costs, budget)
  const parts = [
    t(strings.turnOne ?? "", { budget }),
    t(strings.turnPairs ?? "", { count: fit.pairs, all: fit.all }),
    t(strings.turnTrios ?? "", { count: fit.trios }),
  ]
  if (fit.alone > 0) parts.push(t(strings.turnAlone ?? "", { count: fit.alone }))
  return parts.join(" · ")
}

// Draws a deck's cost, card count, first-turn line and spread on the editor, and what a previewed change would do to them.
export class DeckSheet {
  private counted = 1
  private shown: [Places, Places | null] = [[], null]

  constructor(
    private readonly root: HTMLElement,
    private readonly rules: Sheet,
    private readonly strings: Strings,
  ) {}

  show(places: Places, after: Places | null): void {
    this.shown = [places, after]
    const now = statsOf(places)
    const next = after ? statsOf(after) : null
    const shown = next ?? now
    this.credits(shown, after !== null)
    writeText(
      this.one("[data-sheet='count']"),
      t(this.strings.cards ?? "", {
        count: statsOf(places).count,
        required: this.rules.required,
        places: this.rules.places,
      }),
    )
    writeText(
      this.one("[data-sheet='turn']"),
      turnLine(
        (after ?? places).filter((card) => card !== null).map((card) => card.cost),
        this.rules.turnBudget,
        this.strings,
      ),
    )
    this.spread(now, next)
  }

  // Once, as the editor opens: the cost counts up to its value.
  intro(): void {
    if (motionReduced()) return
    const start = performance.now()
    const tick = (now: number): void => {
      this.counted = easeOut(Math.min((now - start) / COUNT_MS, 1))
      this.show(...this.shown)
      if (this.counted < 1) window.requestAnimationFrame(tick)
    }
    tick(start)
  }

  private credits(shown: Stats, preview: boolean): void {
    const bar = this.one("[data-sheet='bar']")
    writeText(this.one("[data-sheet='spent']"), String(Math.round(shown.cost * this.counted)))
    if (bar) writeAttribute(bar, "value", String(Math.min(shown.cost, this.rules.budget)))
    const tone = shown.cost > this.rules.budget ? "over" : preview ? "preview" : ""
    writeAttribute(this.one("[data-sheet='credits']")!, "data-tone", tone)
  }

  private spread(now: Stats, after: Stats | null): void {
    for (const chart of this.root.querySelectorAll<HTMLElement>("[data-spread]")) {
      const spread = chart.dataset.spread as Spread
      let bins = 0
      chart.querySelectorAll<HTMLElement>(".deck-hist__bin").forEach((bin, index) => {
        const count = now.spread[spread][index] ?? 0
        const countAfter = (after ?? now).spread[spread][index] ?? 0
        writeHidden(bin, count === 0 && countAfter === 0)
        if (count || countAfter) bins++
        bin.querySelectorAll<HTMLElement>(".deck-hist__cell").forEach((cell, at) => {
          const state = at < Math.min(count, countAfter) ? "on" : at < countAfter ? "add" : at < count ? "gone" : ""
          writeAttribute(cell, "data-state", state)
        })
      })
      writeHidden(chart, bins === 0)
      chart.style.setProperty("--bins", String(bins))
    }
  }

  private one(selector: string): Element | null {
    return this.root.querySelector(selector)
  }
}

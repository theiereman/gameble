import type { Card, Places } from "./deck_editor"
import { averageStats, statsOf, withCard, type Metric, type Reference, type Spread, type Stats } from "./deck_stats"
import { writeAttribute, writeText } from "./dom_writes"
import { t, type Template } from "./i18n"

export type Preview = { index: number; card: Card }

type Strings = Record<string, Template>

const SEGMENTS = 10
const PIPS = 100
const CHANGE = 0.004

const METRICS: Record<Metric, { max: number; better: number; percent: boolean }> = {
  attack: { max: 10, better: 1, percent: false },
  defence: { max: 5, better: 1, percent: false },
  hit: { max: 1, better: 1, percent: true },
  dodge: { max: 1, better: 1, percent: true },
  damage: { max: 9, better: 1, percent: false },
  riposte: { max: 9, better: -1, percent: false },
}

const RADAR: Record<string, { level: (stats: Stats) => number; figure: (stats: Stats) => number; percent?: boolean }> =
  {
    attack: { level: (stats) => stats.attack / 10, figure: (stats) => stats.attack },
    defence: { level: (stats) => stats.defence / 5, figure: (stats) => stats.defence },
    hit: { level: (stats) => stats.hit, figure: (stats) => stats.hit, percent: true },
    front: { level: (stats) => stats.frontDefence / 5, figure: (stats) => stats.frontDefence },
    damage: { level: (stats) => stats.damage / 6, figure: (stats) => stats.damage },
  }

const clamp = (level: number): number => Math.min(Math.max(level, 0), 1)

// The same geometry as deck_radar_point on the server: axis 0 straight up, the others clockwise.
export function radarPoints(stats: Stats): string {
  const axes = Object.values(RADAR)
  return axes
    .map(({ level }, axis) => {
      const angle = ((-90 + (360 / axes.length) * axis) * Math.PI) / 180
      const radius = 12 + 118 * clamp(level(stats))
      return `${(160 + radius * Math.cos(angle)).toFixed(1)},${(160 + radius * Math.sin(angle)).toFixed(1)}`
    })
    .join(" ")
}

// Draws a deck's figures on the editor's sheet, credits and spread, and what a hovered card would change in them.
export class DeckSheet {
  constructor(
    private readonly root: HTMLElement,
    private readonly reference: Reference,
    private readonly budget: number,
    private readonly strings: Strings,
  ) {
    const average = this.root.querySelector('[data-radar="average"]')
    if (average) writeAttribute(average, "points", radarPoints(averageStats(reference)))
  }

  show(places: Places, preview: Preview | null): void {
    const now = statsOf(places, this.reference)
    const after = preview ? statsOf(withCard(places, preview.index, preview.card), this.reference) : null
    this.radar(now, after)
    this.scores(now, after)
    this.credits(places, now, after, preview)
    this.spread(now, after)
    writeText(this.one('[data-sheet="count"]'), t(this.strings.cards ?? "", { count: now.count }))
  }

  private radar(now: Stats, after: Stats | null): void {
    const shown = after ?? now
    writeAttribute(this.one('[data-radar="deck"]')!, "points", radarPoints(now))
    const preview = this.one('[data-radar="preview"]')!
    writeAttribute(preview, "data-shown", String(after !== null))
    if (after) writeAttribute(preview, "points", radarPoints(after))
    for (const [axis, { figure, percent }] of Object.entries(RADAR))
      writeText(this.one(`[data-radar-value="${axis}"]`), this.format(figure(shown), percent ?? false))
  }

  private scores(now: Stats, after: Stats | null): void {
    for (const row of this.root.querySelectorAll<HTMLElement>("[data-metric]")) {
      const metric = row.dataset.metric as Metric
      const { max, better, percent } = METRICS[metric]
      const lit = Math.round(clamp(now[metric] / max) * SEGMENTS)
      const litAfter = Math.round(clamp((after ?? now)[metric] / max) * SEGMENTS)
      row.querySelectorAll<HTMLElement>(".gauge__segment").forEach((segment, index) => {
        segment.classList.toggle("gauge__segment--lit", index < Math.min(lit, litAfter))
        const change = index < litAfter && index >= lit ? "add" : index < lit && index >= litAfter ? "lose" : ""
        writeAttribute(segment, "data-change", change)
      })
      writeText(row.querySelector("[data-metric-value]"), this.format((after ?? now)[metric], percent))
      this.delta(row.querySelector("[data-metric-delta]"), after ? after[metric] - now[metric] : 0, better, percent)
    }
  }

  private credits(places: Places, now: Stats, after: Stats | null, preview: Preview | null): void {
    const shown = after ?? now
    const left = this.budget - shown.cost
    const figure = this.one('[data-sheet="left"]')!
    writeText(figure, String(left))
    writeAttribute(figure, "data-tone", left < 0 ? "over" : "")
    writeText(this.one('[data-sheet="spent"]'), t(this.strings.budget ?? "", { cost: shown.cost }))
    const tag = this.one('[data-sheet="budget-tag"]')!
    const out = preview ? places[preview.index] : null
    const words = !preview
      ? t(this.strings.budgetLeft ?? "", { left })
      : left < 0
        ? t(this.strings.budgetOver ?? "", { over: -left })
        : out
          ? t(this.strings.budgetReplace ?? "", { out: out.title, left })
          : t(this.strings.budgetAdd ?? "", { cost: preview.card.cost, left })
    writeText(tag, words)
    writeAttribute(tag, "data-tone", !preview ? "now" : left < 0 ? "over" : "fits")
    writeText(this.one('[data-sheet="power"]'), String(shown.power))
    this.delta(this.one('[data-sheet="power-delta"]'), after ? after.power - now.power : 0, 1, false, true)
    this.pips(places, preview)
  }

  private pips(places: Places, preview: Preview | null): void {
    const states: [string, string][] = []
    places.forEach((card, index) => {
      if (card && index !== preview?.index)
        for (let unit = 0; unit < card.cost; unit++) states.push(["card", card.rarity])
    })
    if (preview) for (let unit = 0; unit < preview.card.cost; unit++) states.push(["preview", ""])
    while (states.length < this.budget) states.push(["free", ""])
    while (states.length < PIPS) states.push(["zone", ""])
    this.root.querySelectorAll<HTMLElement>(".deck-pips__pip").forEach((pip, index) => {
      const [state, rarity] = states[index] ?? ["zone", ""]
      writeAttribute(pip, "data-state", index >= this.budget && state !== "zone" ? "over" : state)
      writeAttribute(pip, "data-rarity", rarity)
    })
  }

  private spread(now: Stats, after: Stats | null): void {
    for (const chart of this.root.querySelectorAll<HTMLElement>("[data-spread]")) {
      const spread = chart.dataset.spread as Spread
      chart.querySelectorAll<HTMLElement>(".deck-hist__bin").forEach((bin, index) => {
        const count = now.spread[spread][index] ?? 0
        const countAfter = (after ?? now).spread[spread][index] ?? 0
        writeText(bin.querySelector(".deck-hist__count"), countAfter ? String(countAfter) : "")
        bin.querySelectorAll<HTMLElement>(".deck-hist__cell").forEach((cell, at) => {
          const state = at < Math.min(count, countAfter) ? "on" : at < countAfter ? "add" : at < count ? "gone" : ""
          writeAttribute(cell, "data-state", state)
        })
      })
    }
  }

  private delta(element: Element | null, change: number, better: number, percent: boolean, whole = false): void {
    if (!element) return
    const shown = Math.abs(change) > CHANGE
    const sign = change > 0 ? "+" : "−"
    const size = Math.abs(change)
    const words = percent
      ? t(this.strings.points ?? "", { value: `${sign}${Math.round(size * 100)}` })
      : `${sign}${whole ? String(Math.round(size)) : this.decimal(size)}`
    writeText(element, shown ? words : "")
    writeAttribute(element, "data-tone", shown ? (change * better > 0 ? "up" : "down") : "")
  }

  private format(value: number, percent: boolean): string {
    return percent ? t(this.strings.percent ?? "", { value: Math.round(value * 100) }) : this.decimal(value)
  }

  private decimal(value: number): string {
    return value.toFixed(1).replace(".", String(this.strings.decimalSeparator ?? "."))
  }

  private one(selector: string): Element | null {
    return this.root.querySelector(selector)
  }
}

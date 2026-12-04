import { type Card, type Places } from "./deck_editor"
import { averageStats, statsOf, withCard, type Metric, type Reference, type Spread, type Stats } from "./deck_stats"
import { writeAttribute, writeData, writeHidden, writeText } from "./dom_writes"
import { t, type Template } from "./i18n"
import { motionReduced } from "./motion"

export type Preview = { index: number; card: Card }

type Strings = Record<string, Template>

type Scale = { max: number; better: number; percent: boolean }

// A full gauge is the best card the catalogue allows, ATK 10 and DEF 5; the worst riposte comes from ATK 1, DEF 1.
export function scalesOf(reference: Reference): Record<Metric, Scale> {
  const bestHit = 10 / (10 + reference.defence)
  return {
    hit: { max: bestHit, better: 1, percent: true },
    damage: { max: bestHit * Math.max(10 - reference.defence, 0), better: 1, percent: false },
    dodge: { max: 5 / (reference.attack + 5), better: 1, percent: true },
    riposte: {
      max: (1 - 1 / (1 + reference.defence)) * Math.max(reference.attack - 1, 0),
      better: -1,
      percent: false,
    },
    defence: { max: 5, better: 1, percent: false },
  }
}

const RADAR: readonly Metric[] = ["hit", "damage", "dodge", "defence"]

const share = (value: number, max: number): number => (max > 0 ? Math.min(Math.max(value / max, 0), 1) : 0)

const percent = (level: number): string => `${(level * 100).toFixed(1)}%`

const COUNT_MS = 500
const OPENING_MS = 600

const easeOut = (progress: number): number => 1 - (1 - progress) ** 3

// The same geometry as deck_radar_point on the server: axis 0 straight up, the others clockwise.
export function radarPoints(stats: Stats, scales: Record<Metric, Scale>): string {
  return RADAR.map((metric, axis) => {
    const angle = ((-90 + (360 / RADAR.length) * axis) * Math.PI) / 180
    const radius = 8 + 94 * share(stats[metric], scales[metric].max)
    return `${(192 + radius * Math.cos(angle)).toFixed(1)},${(144 + radius * Math.sin(angle)).toFixed(1)}`
  }).join(" ")
}

// Draws a deck's figures on the editor's sheet, dock and credits, and what a previewed card would change in them.
export class DeckSheet {
  private readonly scales: Record<Metric, Scale>
  private readonly average: Stats
  private counted = 1
  private shown: [Places, Preview | null] = [[], null]

  constructor(
    private readonly root: HTMLElement,
    private readonly reference: Reference,
    private readonly budget: number,
    private readonly strings: Strings,
  ) {
    this.scales = scalesOf(reference)
    this.average = averageStats(reference)
    const average = this.root.querySelector('[data-radar="average"]')
    if (average) writeAttribute(average, "points", radarPoints(this.average, this.scales))
  }

  show(places: Places, preview: Preview | null): void {
    this.shown = [places, preview]
    const now = statsOf(places, this.reference)
    const after = preview ? statsOf(withCard(places, preview.index, preview.card), this.reference) : null
    this.radar(now, after)
    this.figures(now, after)
    this.credits(after ?? now, preview)
    this.spread(now, after)
  }

  // Once, as the editor opens: the stylesheet grows the shapes while the figures count up to their values.
  intro(): void {
    if (motionReduced()) return
    writeData(this.root, "opening", "")
    window.setTimeout(() => writeData(this.root, "opening", null), OPENING_MS)
    const start = performance.now()
    const tick = (now: number): void => {
      this.counted = easeOut(Math.min((now - start) / COUNT_MS, 1))
      this.show(...this.shown)
      if (this.counted < 1) window.requestAnimationFrame(tick)
    }
    tick(start)
  }

  private radar(now: Stats, after: Stats | null): void {
    writeAttribute(this.one('[data-radar="deck"]')!, "points", radarPoints(now, this.scales))
    const preview = this.one('[data-radar="preview"]')!
    writeAttribute(preview, "data-shown", String(after !== null))
    if (after) writeAttribute(preview, "points", radarPoints(after, this.scales))
    const shown = after ?? now
    for (const metric of RADAR)
      writeText(this.one(`[data-radar-value="${metric}"]`), this.format(shown[metric], this.scales[metric].percent))
  }

  private figures(now: Stats, after: Stats | null): void {
    for (const row of this.root.querySelectorAll<HTMLElement>("[data-metric]")) {
      const metric = row.dataset.metric as Metric
      const { max, better, percent: inPercent } = this.scales[metric]
      const before = share(now[metric], max)
      const shown = share((after ?? now)[metric], max)
      const gauge = row.querySelector<HTMLElement>(".deck-figures__gauge")
      if (gauge) {
        gauge.style.setProperty("--gauge-base", percent(Math.min(before, shown)))
        gauge.style.setProperty("--gauge-change", percent(Math.abs(shown - before)))
        gauge.style.setProperty("--gauge-average", percent(share(this.average[metric], max)))
        writeData(gauge, "change", shown > before ? "add" : shown < before ? "lose" : null)
      }
      writeText(row.querySelector("[data-metric-value]"), this.format((after ?? now)[metric], inPercent))
      this.delta(row.querySelector("[data-metric-delta]"), after ? after[metric] - now[metric] : 0, better, inPercent)
    }
  }

  private credits(shown: Stats, preview: Preview | null): void {
    writeText(this.one('[data-sheet="spent"]'), String(Math.round(shown.cost * this.counted)))
    const tone = shown.cost > this.budget ? "over" : preview ? "preview" : ""
    writeAttribute(this.one('[data-sheet="credits"]')!, "data-tone", tone)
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

  private delta(element: Element | null, change: number, better: number, inPercent: boolean): void {
    if (!element) return
    const size = Math.abs(change)
    const shown = inPercent ? Math.round(size * 100) > 0 : size >= 0.05
    const sign = change > 0 ? "+" : "−"
    const words = inPercent
      ? t(this.strings.points ?? "", { value: `${sign}${Math.round(size * 100)}` })
      : `${sign}${this.decimal(size)}`
    writeText(element, shown ? words : "")
    writeAttribute(element, "data-tone", shown ? (change * better > 0 ? "up" : "down") : "")
  }

  private format(value: number, inPercent: boolean): string {
    const counted = value * this.counted
    return inPercent ? t(this.strings.percent ?? "", { value: Math.round(counted * 100) }) : this.decimal(counted)
  }

  private decimal(value: number): string {
    return value.toFixed(1).replace(".", String(this.strings.decimalSeparator ?? "."))
  }

  private one(selector: string): Element | null {
    return this.root.querySelector(selector)
  }
}

import type { Card, Places } from "./deck_editor"

export type Spread = "attack" | "defence" | "cost"

export const SPREADS: Record<Spread, readonly [number, number]> = { attack: [1, 10], defence: [1, 5], cost: [2, 16] }

export type Stats = {
  count: number
  cost: number
  spread: Record<Spread, number[]>
}

function spreadOf(cards: readonly Card[], spread: Spread): number[] {
  const [from, to] = SPREADS[spread]
  const bins = Array.from({ length: to - from + 1 }, () => 0)
  for (const card of cards) {
    const at = card[spread] - from
    if (at >= 0 && at < bins.length) bins[at] = (bins[at] ?? 0) + 1
  }
  return bins
}

export function statsOf(places: Places): Stats {
  const cards = places.filter((card): card is Card => card !== null)
  return {
    count: cards.length,
    cost: cards.reduce((sum, card) => sum + card.cost, 0),
    spread: { attack: spreadOf(cards, "attack"), defence: spreadOf(cards, "defence"), cost: spreadOf(cards, "cost") },
  }
}

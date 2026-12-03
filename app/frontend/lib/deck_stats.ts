import type { Card, Places } from "./deck_editor"

export const FRONT = 3

export type Reference = { attack: number; defence: number }

export type Spread = "attack" | "defence" | "cost"

export const SPREADS: Record<Spread, readonly [number, number]> = { attack: [1, 10], defence: [1, 5], cost: [2, 15] }

export type Metric = "attack" | "defence" | "hit" | "dodge" | "damage" | "riposte"

export type Stats = Record<Metric, number> & {
  count: number
  cost: number
  power: number
  frontDefence: number
  spread: Record<Spread, number[]>
}

const average = (cards: readonly Card[], of: (card: Card) => number): number =>
  cards.length ? cards.reduce((sum, card) => sum + of(card), 0) / cards.length : 0

function spreadOf(cards: readonly Card[], spread: Spread): number[] {
  const [from, to] = SPREADS[spread]
  const bins = Array.from({ length: to - from + 1 }, () => 0)
  for (const card of cards) {
    const at = card[spread] - from
    if (at >= 0 && at < bins.length) bins[at] = (bins[at] ?? 0) + 1
  }
  return bins
}

// The figures of the duel rules against the average card: a hit at ATK / (ATK + DEF), the damage ATK − DEF and the
// riposte of a miss the target's ATK − the shooter's DEF, neither below zero.
export function statsOf(places: Places, reference: Reference): Stats {
  const cards = places.filter((card): card is Card => card !== null)
  const front = places.slice(0, FRONT).filter((card): card is Card => card !== null)
  return {
    count: cards.length,
    cost: cards.reduce((sum, card) => sum + card.cost, 0),
    power: cards.reduce((sum, card) => sum + card.attack, 0),
    attack: average(cards, (card) => card.attack),
    defence: average(cards, (card) => card.defence),
    hit: average(cards, (card) => card.attack / (card.attack + reference.defence)),
    dodge: average(front, (card) => card.defence / (reference.attack + card.defence)),
    frontDefence: average(front, (card) => card.defence),
    damage: average(cards, (card) => Math.max(card.attack - reference.defence, 0)),
    riposte: average(cards, (card) => Math.max(reference.attack - card.defence, 0)),
    spread: { attack: spreadOf(cards, "attack"), defence: spreadOf(cards, "defence"), cost: spreadOf(cards, "cost") },
  }
}

// The deck of eight average cards, the yardstick the sheet draws under the deck.
export function averageStats(reference: Reference): Stats {
  const card: Card = {
    ref: "",
    game: "",
    title: "",
    rarity: "",
    attack: reference.attack,
    defence: reference.defence,
    cost: reference.attack + reference.defence,
  }
  return statsOf(
    Array.from({ length: 8 }, () => card),
    reference,
  )
}

export function withCard(places: Places, index: number, card: Card): Places {
  return places.map((held, at) => (at === index ? card : held))
}

// Where a card from the collection would go: the chosen place, else the first empty one.
export function landingOf(places: Places, selected: number | null): number | null {
  if (selected !== null) return selected
  const empty = places.indexOf(null)
  return empty === -1 ? null : empty
}

export const SIZE = 8

export type Card = { ref: string; game: string; title: string; cost: number }

export type Places = readonly (Card | null)[]

export type Refusal = "too_expensive" | "game_in_deck"

export type Undo = { kind: "swap"; index: number; card: Card | null } | { kind: "move"; from: number; to: number }

export const costOf = (places: Places): number => places.reduce((sum, card) => sum + (card?.cost ?? 0), 0)

const othersThan = (places: Places, index: number): Card[] =>
  places.filter((card, at): card is Card => card !== null && at !== index)

export function costAfter(places: Places, index: number, card: Card): number {
  return costOf(othersThan(places, index)) + card.cost
}

export function refusalFor(places: Places, index: number, card: Card, budget: number): Refusal | null {
  if (othersThan(places, index).some((held) => held.game === card.game)) return "game_in_deck"
  return costAfter(places, index, card) > budget ? "too_expensive" : null
}

export function placesOf(refs: readonly (string | null)[], known: ReadonlyMap<string, Card>): Places | null {
  const cards = refs.map((ref) => (ref === null ? null : (known.get(ref) ?? undefined)))
  return cards.some((card) => card === undefined) ? null : (cards as Places)
}

export function undoMove(from: number, to: number): Undo {
  return { kind: "move", from: to, to: from }
}

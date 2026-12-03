import { landingOf } from "./deck_stats"

export const SIZE = 8

export type Card = {
  ref: string
  game: string
  title: string
  cost: number
  attack: number
  defence: number
  rarity: string
}

export const cardOf = (button: HTMLElement): Card => ({
  ref: button.dataset.ref ?? "",
  game: button.dataset.game ?? "",
  title: button.dataset.title ?? "",
  cost: Number(button.dataset.cost),
  attack: Number(button.dataset.attack),
  defence: Number(button.dataset.defence),
  rarity: button.dataset.rarity ?? "",
})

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

export const cardData = (card: Card | null): Record<string, string> => ({
  ref: card?.ref ?? "",
  game: card?.game ?? "",
  title: card?.title ?? "",
  cost: card ? String(card.cost) : "",
  attack: card ? String(card.attack) : "",
  defence: card ? String(card.defence) : "",
  rarity: card?.rarity ?? "",
})

// What a collection card would do: the place it lands on (the chosen one, else the first empty), the card it would
// replace there, and why it cannot, with by how much it passes the budget.
export function entryLook(places: Places, selected: number | null, card: Card, budget: number) {
  const landing = landingOf(places, selected)
  const target = landing === null ? null : (places[landing] ?? null)
  const held = places.some((place) => place?.game === card.game)
  const refusal: Refusal | null =
    landing === null || target?.ref === card.ref
      ? held
        ? "game_in_deck"
        : null
      : refusalFor(places, landing, card, budget)
  const over = landing === null ? 0 : costAfter(places, landing, card) - budget
  return { landing, target, refusal, over }
}

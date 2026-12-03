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

// The cards of the line-up in order, packed from place 1: the empty places all come after them.
export type Formation = readonly Card[]

export type Refusal = "too_expensive" | "game_in_deck"

export const costOf = (cards: Places): number => cards.reduce((sum, card) => sum + (card?.cost ?? 0), 0)

export const placesOf = (formation: Formation): Places => [
  ...formation,
  ...Array.from({ length: Math.max(SIZE - formation.length, 0) }, () => null),
]

export const inserted = (formation: Formation, index: number, card: Card): Formation =>
  formation.length >= SIZE ? formation : [...formation.slice(0, index), card, ...formation.slice(index)]

export const removed = (formation: Formation, index: number): Formation => formation.filter((_, at) => at !== index)

export function moved(formation: Formation, from: number, to: number): Formation {
  const next = [...formation]
  const [card] = next.splice(from, 1)
  if (card) next.splice(to, 0, card)
  return next
}

export function addRefusal(formation: Formation, card: Card): "full" | "game_in_deck" | null {
  if (formation.some((held) => held.game === card.game)) return "game_in_deck"
  return formation.length >= SIZE ? "full" : null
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

// What adding a collection card would do: its game already held, or the budget passed and by how much.
export function entryLook(formation: Formation, card: Card, budget: number): { refusal: Refusal | null; over: number } {
  const over = costOf(formation) + card.cost - budget
  if (formation.some((held) => held.game === card.game)) return { refusal: "game_in_deck", over }
  return { refusal: formation.length < SIZE && over > 0 ? "too_expensive" : null, over }
}

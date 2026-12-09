export type Rules = { budget: number; places: number; required: number; turnBudget: number }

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

// The cards of the deck, the dearest first: the empty places all come after them.
export type Formation = readonly Card[]

export type Refusal = "too_expensive" | "game_in_deck" | "full"

export const costOf = (cards: Places): number => cards.reduce((sum, card) => sum + (card?.cost ?? 0), 0)

const dearestFirst = (a: Card, b: Card): number => b.cost - a.cost || (a.ref < b.ref ? -1 : a.ref > b.ref ? 1 : 0)

const sorted = (cards: readonly Card[]): Formation => [...cards].sort(dearestFirst)

export const placesOf = (formation: Formation, rules: Rules): Places => [
  ...formation,
  ...Array.from({ length: Math.max(rules.places - formation.length, 0) }, () => null),
]

export const inserted = (formation: Formation, card: Card, rules: Rules): Formation =>
  formation.length >= rules.places ? formation : sorted([...formation, card])

export const replaced = (formation: Formation, index: number, card: Card): Formation =>
  sorted(formation.map((held, at) => (at === index ? card : held)))

export const removed = (formation: Formation, index: number): Formation => formation.filter((_, at) => at !== index)

export const mayRemove = (formation: Formation, rules: Rules): boolean => formation.length > rules.required

export const costAfter = (formation: Formation, card: Card, replacing: number | null): number =>
  costOf(formation.filter((_, at) => at !== replacing)) + card.cost

// Why a card cannot join the deck, or take the place of the card at `replacing`; null when it can.
export function refusal(
  formation: Formation,
  card: Card,
  rules: Rules,
  replacing: number | null = null,
): Refusal | null {
  if (formation.some((held, at) => at !== replacing && held.game === card.game)) return "game_in_deck"
  if (replacing === null && formation.length >= rules.places) return "full"
  const after = costAfter(formation, card, replacing)
  if (after <= rules.budget) return null
  // A deck already over the budget takes a swap that lowers its cost, never an addition.
  return replacing !== null && after < costOf(formation) ? null : "too_expensive"
}

export const pointsOver = (formation: Formation, rules: Rules): number => Math.max(costOf(formation) - rules.budget, 0)

export const cardData = (card: Card | null): Record<string, string> => ({
  ref: card?.ref ?? "",
  game: card?.game ?? "",
  title: card?.title ?? "",
  cost: card ? String(card.cost) : "",
  attack: card ? String(card.attack) : "",
  defence: card ? String(card.defence) : "",
  rarity: card?.rarity ?? "",
})

// The deck as it would stand with the card added, or in place of the card at `replacing`; null when it cannot.
export function previewed(formation: Formation, card: Card, rules: Rules, replacing: number | null): Formation | null {
  if (refusal(formation, card, rules, replacing)) return null
  return replacing === null ? inserted(formation, card, rules) : replaced(formation, replacing, card)
}

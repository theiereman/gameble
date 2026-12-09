import { describe, expect, it } from "vitest"
import { dockLine } from "./deck_dock"
import { type Card, type Rules } from "./deck_editor"

const card = (title: string, cost: number): Card => ({
  ref: title,
  game: title,
  title,
  cost,
  attack: 5,
  defence: 3,
  rarity: "rare",
})

const rules: Rules = { budget: 30, places: 12, required: 8, turnBudget: 20 }

const strings = {
  placeFilled: "%{card}, cost %{cost}",
  dockCard: "%{card} · cost %{cost} · %{outcome}",
  dockTotal: "cost %{total} of %{budget}",
  tooExpensive: "Too expensive",
  gameInDeck: "Already in the deck",
  full: "The deck is full.",
}

describe("dockLine", () => {
  const formation = [card("Hades", 13), card("Celeste", 9)]
  const line = (title: string, cost: number, within = rules) =>
    dockLine(formation, { card: card(title, cost) }, within, strings)

  it("tells the cost the deck would have with a chosen card", () => {
    expect(line("Balatro", 5)).toBe("Balatro · cost 5 · cost 27 of 30")
  })

  it("says why a card cannot go in", () => {
    expect(line("Hades", 13)).toBe("Hades · cost 13 · Already in the deck")
    expect(line("Balatro", 10)).toBe("Balatro · cost 10 · Too expensive")
  })

  it("names a chosen place's card", () => {
    expect(dockLine(formation, { place: 1 }, rules, strings)).toBe("Celeste, cost 9")
  })
})

import { describe, expect, it } from "vitest"
import { dockLine } from "./deck_dock"
import { type Card } from "./deck_editor"

const card = (title: string, cost: number): Card => ({
  ref: title,
  game: title,
  title,
  cost,
  attack: 5,
  defence: 3,
  rarity: "rare",
})

const strings = {
  placeFilled: "%{card}, place %{position}",
  dockCard: "%{card} · cost %{cost} · %{outcome}",
  dockPosition: "place %{position}",
  tooExpensiveBy: "Too expensive · +%{over}",
  gameInDeck: "Already in the deck",
  full: "The deck is full.",
}

describe("dockLine", () => {
  const formation = [card("Hades", 13), card("Celeste", 9)]
  const line = (title: string, cost: number, budget = 90) =>
    dockLine(formation, { card: card(title, cost) }, budget, strings)

  it("names the place a chosen card would take", () => {
    expect(line("Balatro", 10)).toBe("Balatro · cost 10 · place 3")
  })

  it("says why a card cannot go in, or by how much it passes the budget", () => {
    expect(line("Hades", 13)).toBe("Hades · cost 13 · Already in the deck")
    expect(line("Balatro", 10, 30)).toBe("Balatro · cost 10 · Too expensive · +2")
  })

  it("names a chosen place's card", () => {
    expect(dockLine(formation, { place: 1 }, 90, strings)).toBe("Celeste, place 2")
  })
})
